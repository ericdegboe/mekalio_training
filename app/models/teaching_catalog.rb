class TeachingCatalog
  # The country of residence suggests familiar labels. Teachers can also
  # specify a different curriculum or discipline in the free-text fields.
  COUNTRIES = {
    "BJ" => [ "Bénin", "+229", :ci ],
    "BF" => [ "Burkina Faso", "+226", :cp1 ],
    "CV" => [ "Cap-Vert", "+238", :portuguese ],
    "CI" => [ "Côte d’Ivoire", "+225", :cp1 ],
    "GM" => [ "Gambie", "+220", :grades ],
    "GH" => [ "Ghana", "+233", :ghana ],
    "GN" => [ "Guinée", "+224", :guinea ],
    "GW" => [ "Guinée-Bissau", "+245", :portuguese ],
    "LR" => [ "Libéria", "+231", :grades ],
    "ML" => [ "Mali", "+223", :mali ],
    "MR" => [ "Mauritanie", "+222", :mauritania ],
    "NE" => [ "Niger", "+227", :ci ],
    "NG" => [ "Nigéria", "+234", :jss ],
    "SN" => [ "Sénégal", "+221", :ci ],
    "SL" => [ "Sierra Leone", "+232", :jss ],
    "TG" => [ "Togo", "+228", :cp1 ]
  }.freeze

  SECONDARY = %w[6e 5e 4e 3e Seconde Première Terminale].freeze
  YEARS = [ "1re année" ] + (2..12).map { |i| "#{i}e année" }
  GRADES = {
    ci: %w[CI CP CE1 CE2 CM1 CM2] + SECONDARY,
    cp1: %w[CP1 CP2 CE1 CE2 CM1 CM2] + SECONDARY,
    guinea: YEARS + [ "Terminale" ],
    mali: YEARS,
    mauritania: (1..6).map { |i| "#{i}AF" } + (1..7).map { |i| "#{i}AS" },
    grades: (1..12).map { |i| "Grade #{i}" },
    portuguese: (1..12).map { |i| "#{i}.º ano" },
    ghana: %w[KG1 KG2 B1 B2 B3 B4 B5 B6 JHS1 JHS2 JHS3 SHS1 SHS2 SHS3],
    jss: (1..6).map { |i| "Primary #{i}" } + %w[JSS1 JSS2 JSS3 SSS1 SSS2 SSS3]
  }.transform_values { |grades| [ "Préscolaire", *grades, "Formation professionnelle", "Supérieur" ] }.freeze

  SECTORS = %w[Public Privé].freeze
  SUBJECTS = [
    "Toutes les matières du primaire", "Mathématiques", "Français", "Lecture et écriture",
    "Pensée critique", "Sciences et technologie", "Histoire et géographie", "Éducation civique",
    "Langues nationales", "Anglais", "Arabe", "Portugais", "SVT", "Physique et chimie",
    "Philosophie", "Informatique", "Arts", "EPS"
  ].freeze
  LOCAL_SUBJECTS = {
    "BJ" => [ "Éducation sociale", "Éducation scientifique et technologique" ],
    "CI" => [ "EDHC", "Activités d’expression et de création" ],
    "SN" => [ "Découverte du monde", "Éducation au développement durable" ],
    "GH" => [ "Creative Arts", "Social Studies" ],
    "NG" => [ "Basic Science", "Social Studies" ]
  }.freeze

  def self.grades_for(country)
    GRADES.fetch(COUNTRIES.dig(country, 2), [])
  end

  def self.subjects_for(country)
    SUBJECTS + LOCAL_SUBJECTS.fetch(country, [])
  end
end
