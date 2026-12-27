# No scope runs the full regression suite. The explicitly selected review
# scope uses genuine release data in meka_v2_test, including the normal
# importer, grader, editor and resolver. Never stub or accept a probe.
module MekaV2ReviewScope
  SCOPE = ENV["MEKA_MATH_SCOPE"].presence
  raise "Périmètre de test inconnu" unless [nil, "V2-1", "V2-2"].include?(SCOPE)
  CALCULATION = SCOPE == "V2-1"
  MATCHING = SCOPE == "V2-2"
  SCOPED = CALCULATION || MATCHING
  CALCULATION_CODES = %w[M-CI-C02 M-CI-C03 M-CI-C04 M-CI-C05 M-CI-C06 M-CI-C07].freeze
  MATCHING_CODES = %w[M-CI-N01 M-CI-N05 M-CI-P01 M-CI-P05].freeze
  CODES = MATCHING ? MATCHING_CODES : CALCULATION_CODES

  if SCOPED
    module ProbeGuard
      def grade(payload, answer)
        unit = payload.fetch("unit")
        raise "Sonde hors vague · #{unit}" if unit.start_with?("M-") && !CODES.include?(unit)
        super
      end
    end
    MekaV2::Grading.singleton_class.prepend(ProbeGuard)
  end

  def import_calculation
    assert_equal CALCULATION_CODES, MekaV2::Sources::MATH_CALCULATION
    MekaV2::Importer.new(subject: "MATH", grade: "CI", lot: "V2-1").run!
  end

  def import_matching
    assert_equal MATCHING_CODES, MekaV2::Sources::MATH_MATCHING
    MekaV2::Importer.new(subject: "MATH", grade: "CI", lot: "V2-2").run!
  end

  def import_review_catalogue
    return MekaV2::Importer.new(grade: "CI").run! unless SCOPED
    MATCHING ? import_matching : import_calculation
    %w[READ CT].each { |subject| MekaV2::Importer.new(subject: subject, grade: "CI").run! }
    assert_equal CODES, CurriculumUnit.where(subject: "MATH").joins(:lessons).order(:code).pluck(:code)
  end
end
