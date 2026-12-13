-- سجل الاستخدام بقى فيه مزوّد: عشان التكلفة تتقري لكل مستخدم لكل مزوّد.
-- الصفوف القديمة كلها كانت جيميناي، فبنتعبّيها كده مرة واحدة.
alter table if exists companion_usage add column if not exists provider text;
update companion_usage set provider = 'gemini' where provider is null;
-- سعر المزوّد التاني مش مخترع في الكود: لو مش متسجل، التكلفة null مش صفر.
alter table companion_usage alter column cost_usd drop not null;
create index if not exists companion_usage_user_provider_time_idx
  on companion_usage (user_id, provider, created_at desc);
