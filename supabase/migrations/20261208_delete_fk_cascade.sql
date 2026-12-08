-- الحذف كان ممكن يفشل بسبب مفتاحين أجنبيين على auth.users لسه ON DELETE NO ACTION:
--   promo_redemptions و vault_watch
-- صف واحد في أي منهم كان بيخلي admin.deleteUser يفشل، والدالة ترجع 500،
-- والمستخدم مايعرفش يحذف حسابه خالص (وده مطلوب في سياسة جوجل).
--
-- بنلاقي القيد بالاسم الحقيقي من الكتالوج بدل ما نخمّنه، ونعيده ON DELETE CASCADE
-- عشان الحذف ينجح والصفوف دي تروح مع صاحبها.
DO $$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT c.conname,
           c.conrelid::regclass::text AS tbl,
           a.attname AS col
      FROM pg_constraint c
      JOIN pg_attribute a
        ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
     WHERE c.confrelid = 'auth.users'::regclass
       AND c.contype = 'f'
       AND c.conrelid IN ('public.promo_redemptions'::regclass, 'public.vault_watch'::regclass)
  LOOP
    EXECUTE format('ALTER TABLE %s DROP CONSTRAINT %I', r.tbl, r.conname);
    EXECUTE format(
      'ALTER TABLE %s ADD CONSTRAINT %I FOREIGN KEY (%I) REFERENCES auth.users(id) ON DELETE CASCADE',
      r.tbl, r.conname, r.col
    );
    RAISE NOTICE 'cascade set on %.%', r.tbl, r.col;
  END LOOP;
END $$;
