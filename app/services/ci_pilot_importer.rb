class CiPilotImporter < CiCurriculumImporter
  UNITS = CiCurriculumImporter::UNITS.select { |unit| %w[M02 L01 PC01].include?(unit.fetch(:code)) }.freeze
  RECEIPT_SOURCE = "ci_pilot"
  RECEIPT_TITLE = "CI · Trois unités à relire"
end
