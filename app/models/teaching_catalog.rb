class TeachingCatalog
  # Each country maps to a dialing code and a set of primary school grade labels.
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

  YEARS = [ "1re année" ] + (2..6).map { |i| "#{i}e année" }
  PRIMARY_GRADES = {
    ci: %w[CI CP CE1 CE2 CM1 CM2],
    cp1: %w[CP1 CP2 CE1 CE2 CM1 CM2],
    guinea: YEARS,
    mali: YEARS,
    mauritania: (1..6).map { |i| "#{i}AF" },
    grades: (1..6).map { |i| "Grade #{i}" },
    portuguese: (1..6).map { |i| "#{i}.º ano" },
    ghana: %w[B1 B2 B3 B4 B5 B6],
    jss: (1..6).map { |i| "Primary #{i}" }
  }.freeze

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
    PRIMARY_GRADES.fetch(COUNTRIES.dig(country, 2), [])
  end

  def self.subjects_for(country)
    SUBJECTS + LOCAL_SUBJECTS.fetch(country, [])
  end
end
