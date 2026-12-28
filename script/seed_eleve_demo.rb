abort "Utiliser exclusivement la base locale de développement." unless Rails.env.development? &&
  ApplicationRecord.connection.current_database == "meka_v2_development"

email = "famille.demo@meka.test"
password = "Cahier-vivant-2026"
family = Pupil::Family.find_or_create_by!(email: email) do |record|
  record.password = password
  record.consented_at = Time.current
end
abort "Le compte de démonstration existe déjà avec un autre accès." unless family.authenticate(password)

MekaV2::Sources::GRADES.each do |grade|
  family.profiles.find_or_create_by!(nickname: "Démo #{grade}") { |child| child.grade = grade }
end
puts "Compte famille de démonstration : #{email}"
