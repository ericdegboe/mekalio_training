module MekaV2
  module Bootstrap
    extend self

    def admin!
      user = User.find_by(role: "admin")
      return user if user
      if ENV["MEKA_ADMIN_EMAIL"].present?
        return User.create!(name: "Admin", email: ENV.fetch("MEKA_ADMIN_EMAIL"), password: ENV.fetch("MEKA_ADMIN_PASSWORD"))
      end
      raise "Seed local requis" unless Rails.env.development?
      # Independent read-only connection. No dump, no password in SQL logs.
      PG.connect(dbname: "meka_admin_development", host: "/tmp", options: "-c default_transaction_read_only=on") do |db|
        rows = db.exec("SELECT name, email, password_digest FROM users WHERE role = 'admin' AND active")
        raise "Compte admin non unique" unless rows.ntuples == 1
        User.create!(rows.first)
      end
    end

    def site!
      user = admin!
      %w[konibench meka_primary_1].each { |name| load Rails.root.join("db/publications/#{name}.rb") }
      load Rails.root.join("db/positions.rb")
      user
    end

    def grades!(codes = Sources::GRADES)
      names = ["Cours d’initiation", "Cours préparatoire 2", "Cours élémentaire 1",
        "Cours élémentaire 2", "Cours moyen 1", "Cours moyen 2"]
      codes.to_h do |code|
        i = Sources::GRADES.index(code)
        labels = TeachingCatalog::COUNTRIES.keys.to_h { |country| [country, TeachingCatalog.grades_for(country)[i]] }
        labels.merge!("FR" => %w[CP CE1 CE2 CM1 CM2 6e][i], "QC" => TeachingCatalog::YEARS[i])
        grade = GradeLevel.find_or_create_by!(code: code) do |row|
          row.assign_attributes(name: names[i], cycle: "primary", age_min: 6+i, age_max: 7+i, position: i+1, local_labels: labels)
        end
        [code, grade]
      end
    end
  end
end
