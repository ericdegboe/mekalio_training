class RenameMathsNotionsNToM < ActiveRecord::Migration[8.0]
  def up
    # Rename CI Maths notions N01..N22 -> M01..M22 (scoped to CI + maths; CP2 M01 is in another chapter)
    execute <<~SQL
      UPDATE notions
      SET code = 'M' || SUBSTRING(notions.code FROM 2),
          updated_at = NOW()
      FROM chapters
      INNER JOIN grade_levels ON grade_levels.id = chapters.grade_level_id
      INNER JOIN subjects ON subjects.id = chapters.subject_id
      WHERE notions.chapter_id = chapters.id
        AND grade_levels.code = 'CI'
        AND subjects.code = 'maths'
        AND notions.code ~ '^N(0[1-9]|1[0-9]|2[0-2])$'
        AND NOT EXISTS (
          SELECT 1 FROM notions existing
          WHERE existing.chapter_id = notions.chapter_id
            AND existing.code = 'M' || SUBSTRING(notions.code FROM 2)
        );
    SQL

    # Update prerequisites & invariants JSONB codes inside CI Maths notions
    execute <<~SQL
      UPDATE notions
      SET prerequisites = regexp_replace(prerequisites::text, '"N(0[1-9]|1[0-9]|2[0-2])"', '"M\\1"', 'g')::jsonb,
          invariants = regexp_replace(invariants::text, '"N01\\.([0-9]+)"', '"M01.\\1"', 'g')::jsonb,
          updated_at = NOW()
      FROM chapters
      INNER JOIN grade_levels ON grade_levels.id = chapters.grade_level_id
      INNER JOIN subjects ON subjects.id = chapters.subject_id
      WHERE notions.chapter_id = chapters.id
        AND grade_levels.code = 'CI'
        AND subjects.code = 'maths';
    SQL

    # Rename CI review_unit mission codes CI-N01-V1 -> CI-M01-V1 and titles N01 · ... -> M01 · ...
    execute <<~SQL
      UPDATE missions
      SET code = regexp_replace(code, '^CI-N(0[1-9]|1[0-9]|2[0-2])(-V[0-9]+)$', 'CI-M\\1\\2'),
          title = regexp_replace(title, '^N(0[1-9]|1[0-9]|2[0-2])(\\s+·\\s+)', 'M\\1\\2'),
          updated_at = NOW()
      WHERE code ~ '^CI-N(0[1-9]|1[0-9]|2[0-2])-V[0-9]+$'
        AND NOT EXISTS (
          SELECT 1 FROM missions existing
          WHERE existing.code = regexp_replace(missions.code, '^CI-N(0[1-9]|1[0-9]|2[0-2])(-V[0-9]+)$', 'CI-M\\1\\2')
        );
    SQL
  end

  def down
    execute <<~SQL
      UPDATE missions
      SET code = regexp_replace(code, '^CI-M(0[1-9]|1[0-9]|2[0-2])(-V[0-9]+)$', 'CI-N\\1\\2'),
          title = regexp_replace(title, '^M(0[1-9]|1[0-9]|2[0-2])(\\s+·\\s+)', 'N\\1\\2'),
          updated_at = NOW()
      WHERE code ~ '^CI-M(0[1-9]|1[0-9]|2[0-2])-V[0-9]+$';
    SQL

    execute <<~SQL
      UPDATE notions
      SET prerequisites = regexp_replace(prerequisites::text, '"M(0[1-9]|1[0-9]|2[0-2])"', '"N\\1"', 'g')::jsonb,
          invariants = regexp_replace(invariants::text, '"M01\\.([0-9]+)"', '"N01.\\1"', 'g')::jsonb,
          updated_at = NOW()
      FROM chapters
      INNER JOIN grade_levels ON grade_levels.id = chapters.grade_level_id
      INNER JOIN subjects ON subjects.id = chapters.subject_id
      WHERE notions.chapter_id = chapters.id
        AND grade_levels.code = 'CI'
        AND subjects.code = 'maths';
    SQL

    execute <<~SQL
      UPDATE notions
      SET code = 'N' || SUBSTRING(notions.code FROM 2),
          updated_at = NOW()
      FROM chapters
      INNER JOIN grade_levels ON grade_levels.id = chapters.grade_level_id
      INNER JOIN subjects ON subjects.id = chapters.subject_id
      WHERE notions.chapter_id = chapters.id
        AND grade_levels.code = 'CI'
        AND subjects.code = 'maths'
        AND notions.code ~ '^M(0[1-9]|1[0-9]|2[0-2])$';
    SQL
  end
end
