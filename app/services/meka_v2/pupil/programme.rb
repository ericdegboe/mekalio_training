module MekaV2
  module Pupil
    module Programme
      SUBJECTS = {
        "MATH" => ["Mathématiques", "mathematiques"],
        "READ" => ["Lecture", "lecture"],
        "CT" => ["Pensée critique", "pensee-critique"]
      }.freeze
      MASTERY = { "mastered" => "Acquise", "review" => "À revoir" }.freeze

      module_function

      def units
        imported = ImportBatch.where(status: "completed").select(Arel.sql("split_part(bundle_name, '/', 3)"))
        catalog = Curriculum.active.where(code: imported, blocks_access: false)
          .where.not(code: "R-CP2-F04").where("channel_policy #>> '{human_observation,if_unchecked}' IS DISTINCT FROM 'hold'")
        audio_only = Exercise.where(role: "LEARNING", curriculum_unit_id: catalog.where(subject: "READ").select(:id))
          .group(:curriculum_unit_id).having("BOOL_AND(#{Voice::BLOCKED_SQL})").select(:curriculum_unit_id)
        catalog.where.not(id: audio_only)
      end

      def ordered(scope)
        scope.order(Arel.sql(Curriculum::ORDER)).order(:code)
      end

      def exercises(unit)
        unit.exercises.where(role: "LEARNING").order(:id)
      end

      def optional?(unit) = unit.optional? || (unit.subject == "READ" && unit.code.end_with?("-T08"))

      def oral?(unit)
        unit.subject == "READ" && (unit.channel_policy["mode"].to_s.include?("oral") || unit.code.match?(/-F\d\d\z/))
      end

      def next_unit(unit)
        sequence = ordered(units.where(subject: unit.subject)).to_a
        position = sequence.index(unit)
        sequence[position + 1] if position
      end

      def status(study)
        return "À découvrir" unless study
        MASTERY.fetch(study.phase, "En cours")
      end
    end
  end
end
