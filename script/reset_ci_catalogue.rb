# GRADE=CI bin/rails runner script/reset_ci_catalogue.rb
raise "Réservé au CI local" unless Rails.env.development? && ENV["GRADE"] == "CI" &&
  ApplicationRecord.connection.current_database == "meka_v2_development"

puts MekaV2::CiCatalogue.replace!.to_json
