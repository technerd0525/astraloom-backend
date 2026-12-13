ALTER TABLE "Application" ADD COLUMN "number" INTEGER;

WITH ordered AS (
  SELECT "id", ROW_NUMBER() OVER (ORDER BY "createdAt" ASC, "id" ASC) AS n
  FROM "Application"
)
UPDATE "Application" AS application
SET "number" = ordered.n
FROM ordered
WHERE application."id" = ordered."id";

CREATE SEQUENCE "Application_number_seq";

SELECT setval(
  '"Application_number_seq"',
  GREATEST(COALESCE((SELECT MAX("number") FROM "Application"), 1), 1),
  (SELECT COUNT(*) FROM "Application") > 0
);

ALTER TABLE "Application" ALTER COLUMN "number" SET DEFAULT nextval('"Application_number_seq"');
ALTER TABLE "Application" ALTER COLUMN "number" SET NOT NULL;
ALTER SEQUENCE "Application_number_seq" OWNED BY "Application"."number";

CREATE UNIQUE INDEX "Application_number_key" ON "Application"("number");
