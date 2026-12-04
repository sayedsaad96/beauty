-- Placeholder legal text is permitted only in local and staging environments.
do $$
begin
  if coalesce(current_setting('beauty.seed_environment', true), '') not in ('local', 'staging') then
    raise exception 'Draft legal documents may only be seeded in local or staging';
  end if;
  if exists (select 1 from public.feature_flags where environment = 'prod') then
    raise exception 'Draft legal documents cannot be seeded in a database configured for production';
  end if;
end
$$;

insert into public.legal_documents (doc_type, version, locale, body_md, status, published_at)
select doc_type::public.legal_doc_type, 1, 'ar', 'مسودة — بانتظار المراجعة القانونية (OD-07)', 'PUBLISHED', now()
from (values
  ('TERMS'), ('PRIVACY'), ('CONTENT_POLICY'), ('COLLABORATION_TERMS'),
  ('HOME_VISIT_SAFETY'), ('RIGHTS_DECLARATION')
) as seed(doc_type)
on conflict (doc_type, locale, version) do nothing;
