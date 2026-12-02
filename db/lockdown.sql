-- Supabase 공개 API(anon·authenticated 역할) 차단.
--
-- 앱은 Supabase API 를 쓰지 않고 DATABASE_URL 로 postgres 역할에 직접 붙습니다.
-- postgres 는 모든 표의 소유자이고 BYPASSRLS 라서 아래를 적용해도 앱 동작은 그대로입니다.
-- 막히는 것은 <프로젝트>.supabase.co/rest/v1 로 들어오는 anon·authenticated 요청뿐입니다.
--
-- 다시 실행해도 됩니다. 새 표를 만들면 이 파일을 한 번 더 돌리면 됩니다.

-- 1) 모든 표에 RLS 켜기 (정책 0개 = anon·authenticated 는 행을 하나도 못 봄)
DO $$
DECLARE t record;
BEGIN
  FOR t IN SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p')
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t.relname);
  END LOOP;
END $$;

-- 2) 뷰는 RLS 대상이 아니고 소유자 권한으로 돌기 때문에, 부르는 사람 권한으로 돌게 바꿈
DO $$
DECLARE v record;
BEGIN
  FOR v IN SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relkind = 'v'
  LOOP
    EXECUTE format('ALTER VIEW public.%I SET (security_invoker = true)', v.relname);
  END LOOP;
END $$;

-- 3) 권한 자체도 회수 (표·뷰·시퀀스·함수)
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM anon, authenticated;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon, authenticated;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM anon, authenticated, PUBLIC;

-- 4) 앞으로 postgres 가 만드는 객체에도 자동으로 권한이 붙지 않게
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES    FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon, authenticated, PUBLIC;
