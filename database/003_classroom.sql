create table if not exists ailive_private.players (
 code text not null references ailive_private.events(code),
 voter_hash text not null,
 nickname text not null,
 created_at timestamptz not null default now(),
 primary key(code,voter_hash), unique(code,nickname)
);
alter table ailive_private.players enable row level security;
revoke all on ailive_private.players from public,anon,authenticated;
CREATE OR REPLACE FUNCTION ailive_private.dispatch(op text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
#variable_conflict use_column
declare e ailive_private.events%rowtype; c text:=upper(trim(coalesce(p->>'code',''))); u uuid:=auth.uid(); q jsonb; t text; a jsonb; v text; h text; n int; idx int; st int; result jsonb; nick text; approved text; inserted bigint; x jsonb; counts jsonb; total int; 
begin
 if op='create' or op='list' then
 if u is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then raise exception 'Host login required' using errcode='42501'; end if;
 if op='list' then return coalesce((select jsonb_agg(jsonb_build_object('code',code,'title',title,'created',created_at) order by created_at desc) from ailive_private.events where owner_id=u),'[]'::jsonb); end if;
 perform ailive_private.validate_bank(p->'bank');
 if (select count(*) from ailive_private.events where owner_id=u)>=100 then raise exception 'Event limit'; end if;
 c:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
 insert into ailive_private.events(code,owner_id,title,bank) values(c,u,p->>'title',p->'bank');
 return jsonb_build_object('code',c);
 end if;
 if c !~ '^[A-F0-9]{10}$' then raise exception 'Invalid activity code'; end if;
 if op in ('control','edit','moderate') then select * into e from ailive_private.events where code=c for update; elsif op='vote' then select * into e from ailive_private.events where code=c for share; else select * into e from ailive_private.events where code=c; end if;
 if not found then raise exception 'Activity not found'; end if;
 q:=e.bank->e.active; if e.active<0 then q:=null; end if; t:=q->>'type';
 if op in ('host','control','edit','moderate','export') then
 if u is null or u<>e.owner_id or coalesce(auth.jwt()->>'is_anonymous','false')='true' then raise exception 'Host permission required' using errcode='42501'; end if;
 end if;
 if op='join' then
 v:=p->>'voter'; if v is null or v !~ '^[a-f0-9]{64}$' then raise exception 'Invalid anonymous token'; end if;
 h:=encode(sha256(convert_to(c||v,'UTF8')),'hex');
 perform pg_advisory_xact_lock(hashtextextended(c,0));
 select pl.nickname into nick from ailive_private.players pl where pl.code=c and pl.voter_hash=h;
 if found then return jsonb_build_object('nickname',nick); end if;
 nick:=trim(coalesce(p->>'nickname',''));
 if nick !~ '^(星星|月亮|太陽|海豚|小熊|企鵝|貓咪|兔子|松鼠|雲朵|火箭|彩虹|森林|海洋|銀河|小鹿|熊貓|鯨魚|風車|燈塔)[0-9]{4}$' then raise exception 'Choose an activity nickname'; end if;
 if (select count(*) from ailive_private.players where code=c)>=1000 then raise exception 'Activity is full'; end if;
 if exists(select 1 from ailive_private.players pl where pl.code=c and pl.nickname=nick) then raise exception '此暱稱已有人使用，請換一組數字'; end if;
 insert into ailive_private.players(code,voter_hash,nickname) values(c,h,nick);
 return jsonb_build_object('nickname',nick);
 elsif op='edit' then
 if e.active>=0 or exists(select 1 from ailive_private.answers where code=c) then raise exception 'Bank locked after starting'; end if;
 perform ailive_private.validate_bank(p->'bank');
 update ailive_private.events set bank=p->'bank' where code=c; return '{"ok":true}';
 elsif op='control' then
 case p->>'action'
 when 'open' then
 idx:=(p->>'index')::int; if idx is null or idx<0 or idx>=jsonb_array_length(e.bank) then raise exception 'Invalid question index'; end if;
 update ailive_private.events set active=idx,phase=1,is_open=true,reveal=false where code=c;
 when 'close' then update ailive_private.events set is_open=false where code=c;
 when 'reveal' then update ailive_private.events set reveal=true,is_open=false where code=c;
 when 'second' then if t is distinct from 'double' or e.phase<>1 then raise exception 'Not a first-round double vote'; end if;
 update ailive_private.events set phase=2,is_open=true,reveal=false where code=c;
 when 'end' then update ailive_private.events set active=-1,is_open=false,reveal=false where code=c;
 else raise exception 'Unknown action'; end case;
 return '{"ok":true}';
 elsif op='moderate' then
 if coalesce(p->>'approval','') not in ('approved','rejected') then raise exception 'Invalid approval'; end if;
 update ailive_private.answers set approval=p->>'approval' where code=c and id=(p->>'id')::bigint and jsonb_typeof(answer)='string';
 return jsonb_build_object('ok',found);
 elsif op='export' then
 return coalesce((select jsonb_agg(jsonb_build_object('question',q+1,'phase',phase,'answer',answer,'approval',approval,'time',created_at) order by id) from ailive_private.answers where code=c),'[]'::jsonb);
 elsif op='vote' then
 if not e.is_open or e.active<0 or (p->>'index')::int is distinct from e.active or (p->>'phase')::int is distinct from e.phase then raise exception 'Question closed or changed'; end if;
 v:=p->>'voter'; if v is null or v !~ '^[a-f0-9]{64}$' then raise exception 'Invalid anonymous token'; end if;
 h:=encode(sha256(convert_to(c||v,'UTF8')),'hex'); if not exists(select 1 from ailive_private.players pl where pl.code=c and pl.voter_hash=h) then raise exception 'Join activity first'; end if; a:=p->'answer'; approved:='approved';
 if t in ('wordcloud','open') then
 if coalesce(jsonb_typeof(a),'')<>'string' then raise exception 'Text required'; end if;
 v:=trim(a#>>'{}'); if length(v) not between 1 and (case when t='wordcloud' then 30 else 300 end) then raise exception 'Text length invalid'; end if;
 a:=to_jsonb(v); approved:='pending';
 else
 if coalesce(jsonb_typeof(a),'')<>'array' then raise exception 'Options required'; end if;
 n:=jsonb_array_length(a);
 if n<1 or n>jsonb_array_length(q->'options') or (t<>'multiple' and n<>1) then raise exception 'Invalid selection count'; end if;
 for x in select value from jsonb_array_elements(a) loop
 if jsonb_typeof(x)<>'number' or x::text !~ '^[0-9]+$' or (x::text)::int>=jsonb_array_length(q->'options') then raise exception 'Invalid option'; end if;
 end loop;
 if (select count(distinct value) from jsonb_array_elements(a))<>n then raise exception 'Duplicate options'; end if;
 end if;
 insert into ailive_private.answers(code,q,phase,voter_hash,answer,approval) values(c,e.active,e.phase,h,a,approved) on conflict(code,q,phase,voter_hash) do nothing returning id into inserted;
 return jsonb_build_object('ok',true,'duplicate',inserted is null);
 elsif op not in ('state','screen','host') then raise exception 'Unknown operation'; end if;
 result:=jsonb_build_object('code',c,'title',e.title,'index',e.active,'phase',e.phase,'open',e.is_open,'reveal',e.reveal,'size',jsonb_array_length(e.bank),'question',case when q is null then null else jsonb_build_object('prompt',q->'prompt','type',q->'type','options',q->'options','group',q->'group') end);
 if op in ('host','screen') then
 result:=result||jsonb_build_object('player_count',(select count(*) from ailive_private.players where code=c),'players',coalesce((select jsonb_agg(pl.nickname order by pl.created_at) from ailive_private.players pl where pl.code=c),'[]'::jsonb),'submitted',(select count(*) from ailive_private.answers where code=c and q=e.active and phase=e.phase));
 end if;
 if op='state' then
 v:=p->>'voter'; if v ~ '^[a-f0-9]{64}$' then h:=encode(sha256(convert_to(c||v,'UTF8')),'hex'); result:=result||jsonb_build_object('nickname',(select pl.nickname from ailive_private.players pl where pl.code=c and pl.voter_hash=h),'answered',exists(select 1 from ailive_private.answers where code=c and q=e.active and phase=e.phase and voter_hash=h)); end if;
 return result;
 end if;
 if op='host' then result:=result||jsonb_build_object('bank',e.bank,'pending',coalesce((select jsonb_agg(jsonb_build_object('id',id,'answer',answer,'question',q+1) order by id) from (select * from ailive_private.answers where code=c and approval='pending' order by id limit 100) s),'[]'::jsonb)); end if;
 if e.active>=0 and (op='host' or e.reveal) then
 select count(*) into total from ailive_private.answers where code=c and q=e.active and phase=e.phase and approval='approved';
 if t in ('wordcloud','open') then
 select coalesce(jsonb_agg(jsonb_build_object('label',label,'count',cnt) order by cnt desc,label),'[]'::jsonb) into counts from (select answer#>>'{}' label,count(*) cnt from ailive_private.answers where code=c and q=e.active and phase=e.phase and approval='approved' group by 1 order by 2 desc limit 100) s;
 else
 select coalesce(jsonb_agg(jsonb_build_object('label',label,'count',cnt,'first',first_count) order by i),'[]'::jsonb) into counts from (select i, label,(select count(*) from ailive_private.answers where code=c and q=e.active and phase=e.phase and approval='approved' and answer @> jsonb_build_array(i-1)) cnt,(select count(*) from ailive_private.answers where code=c and q=e.active and phase=1 and approval='approved' and answer @> jsonb_build_array(i-1)) first_count from jsonb_array_elements_text(q->'options') with ordinality as o(label,i)) s;
 end if;
 result:=result||jsonb_build_object('counts',counts,'total',total,'explanation',case when e.reveal or op='host' then q->'explanation' else null end);
 end if;
 return result;
end $function$
;

