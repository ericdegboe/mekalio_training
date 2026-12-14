require "test_helper"

class PublicLabTest < ActionDispatch::IntegrationTest
  def sign_in_as(role)
    user = User.create!(role: role, email: "#{role}@example.org", name: role, password: "local-test-password", active: true)
    post login_path, params: { email: user.email, password: "local-test-password" }
  end

  test "public pages use the MeKalio name and wordmark" do
    [ root_path, meka_one_path, konibench_path, experts_path, expert_position_path("enseignant"), expert_position_path("annotateur"), beta_path, contact_path ].each do |path|
      get path
      assert_response :success
      assert_select "title", /MeKalio/
      assert_select "header .brand img[alt='MEKALIO'][src^='/lab/mekalio.svg']"
      assert_select "header a[href=?]", beta_path, count: 0
      assert_select "footer a[href=?]", beta_path, "Programme bêta"
      assert_select "footer .brand[aria-label='MEKALIO – Accueil']"
      assert_select "link[rel=icon][type='image/svg+xml'][href^='/lab/favicon.svg']"
      assert_select "link[rel=apple-touch-icon][href^='/meka-lab-icon.png']"
      assert_not_includes response.body, "Meka Lab"
    end
  end

  test "visitors see the lab on the root and cannot reach workspaces" do
    [ root_path, lab_path ].each do |path|
      get path
      assert_response :success
      assert_select "h1", "Nous concevons des modèles d’IA spécialisés pour l’éducation."
      assert_select ".intro p", /Nos modèles s’adaptent à chaque apprenant.*en local sur des smartphones/
      assert_select ".hero img", count: 1
      assert_select ".hero button", count: 0
      assert_select ".intro", text: /RAM|hors ligne/, count: 0
      assert_select ".actions a", count: 2
      assert_select ".actions a[href=?]", "#specialisation", /En savoir plus/
      assert_select "#specialisation h2", "Notre vision pour l’IA éducative"
      assert_select "#specialisation h2 + svg[aria-hidden=true]"
      assert_select "#specialisation .matrix-route", count: 4 do
        assert_select ".matrix-tile", count: 4
        assert_select ".matrix-destination", count: 4
      end
      assert_select "#specialisation > div > p", count: 2
      assert_select ".hero + #specialisation + #apprentissages" do
        assert_select ".model-intro" do
          assert_select "h2", /Découvrez MEKA[[:space:]]1/
          assert_select "p:first-of-type", /MEKA 1 est notre premier modèle.*élèves du primaire en Afrique de l’Ouest/
          assert_select "p", /mathématiques, la lecture et la pensée critique/
          assert_select "p", /indice ou reformule la question/
          assert_select "a[href=?]", meka_one_path, /En savoir plus sur MEKA 1/
        end
        assert_select ".subjects article", count: 3
        assert_select ".subjects article svg[aria-hidden=true]", count: 3
        assert_select "details", count: 0
      end
      assert_select "#links a", count: 3
      assert_select "#links a[href=?]", konibench_path, "KoniBench"
      assert_select "footer a[href=?]", konibench_path, "KoniBench"
      assert_select "header nav a[href=?]", contact_path, /Contact/
      assert_select "header nav a[href=?]", login_path, count: 0
      assert_select "footer a[href=?]", contact_path
      assert_select "#apprentissages + #participer" do
        assert_select "section", count: 2
        assert_select "svg[aria-hidden=true]", count: 2
        assert_select "svg .touch, svg [transform^=matrix]", count: 0
        assert_select "p", /experts de différentes disciplines/
        assert_select "a[href=?]", experts_path, /Voir les offres/
        assert_select "a[href=?]", beta_path, /Rejoindre le programme bêta/
      end
      assert_select "#links a[href=?]", meka_one_path, "MEKA 1"
      assert_select ".actions a[href=?]", meka_one_path, /Découvrir notre modèle MEKA 1/
      assert_select "header nav a[href=?]", experts_path, "Experts"
      assert_select "footer a[href=?]", experts_path
      assert_select "footer a[href=?]", beta_path
      assert_select ".reading text", count: 16, text: /\A[LIRE]\z/
      assert_select ".reading .answer", count: 8
      assert_select "form, #demo, .duel, .eyebrow", count: 0
      assert_select "footer a[href=?]", login_path, count: 0
      assert_select "footer a[href=?] .footer-symbol use", root_path, count: 4
      assert_select "footer .brand + nav a[href=?]", meka_one_path
    end
    [ admin_root_path, expert_root_path, admin_experts_path, admin_contact_messages_path ].each do |path|
      get path
      assert_redirected_to login_path
    end
    get login_path
    assert_response :success
  end

  test "MeKalio's mission is general and regional details belong to specific projects and openings" do
    { root_path => ".hero, #specialisation, #participer", experts_path => ".hero", contact_path => "#contact" }.each do |path, selector|
      get path
      assert_response :success
      assert_select selector, text: /Afrique de l’Ouest|primaire/, count: 0
      assert_no_match(/Afrique de l’Ouest|primaire|MEKA 1/, css_select("meta[name=description]").first["content"])
    end

    [ meka_one_path, konibench_path ].each do |path|
      get path
      assert_match(/primaire en Afrique de l’Ouest/, css_select("meta[name=description]").first["content"])
    end
    get beta_path
    assert_select ".intro p", /MEKA 1.*primaire en Afrique de l’Ouest/
    ExpertApplication::POSITIONS.each_key do |position|
      get expert_position_path(position)
      assert_select ".job-meta", /Afrique de l’Ouest.*Français/m
      assert_match(/Afrique de l’Ouest.*Français/, css_select("meta[name=description]").first["content"])
    end
  end

  test "each opening groups the description beside the application form" do
    ExpertApplication::POSITIONS.each_key do |position|
      get expert_position_path(position)
      assert_select ".job-heading a[href=?]", experts_path(anchor: "offres"), /Toutes les offres/
      assert_select ".job-layout > .job-description" do
        assert_select "section > h2", count: 4
        assert_select "h2#mission-title", "Votre mission"
        assert_select "section[aria-labelledby=mission-title]", text: /MEKA[[:space:]]*1/, count: 0
        assert_select "h2#expectations-title", "Ce que nous attendons"
        assert_select "h2#requirements-title", "Niveau minimum"
        assert_select "h2#compensation-title", "Rémunération"
        assert_select "section[aria-labelledby=compensation-title]" do
          assert_select "p", count: 1
          assert_select "p", "Chaque mission est rémunérée au forfait. Avant d’accepter la mission, vous connaîtrez le montant total proposé, les critères de validation, le mode de règlement et le délai de paiement."
        end
        assert_select "h3", count: 0
      end
      assert_select ".job-description + #candidature form#expert-form"
    end
  end

  test "previous benchmark links still reach KoniBench" do
    get "/mekabench"
    assert_redirected_to konibench_path
    get "/lab/mekabench-primary-v1.json"
    assert_redirected_to "/lab/konibench-primary-v1.json"
    get contact_path(source: "mekabench")
    assert_select "#contact_message_subject[value=?]", "KoniBench Primary v1.0"
  end

  test "KoniBench explains the protocol before the two reference results" do
    get konibench_path
    assert_response :success
    assert_select "h1", "KoniBench"
    assert_select "#links a[aria-current=page]", "KoniBench"
    assert_select "#bench-filter option", count: 10
    assert_select ".hero .actions a[href='#exemple']"
    assert_select "#origine aside:last-child" do
      assert_select "[lang=yo]", "kọ́ni"
      assert_select "p", /yoruba.*enseigner/
      assert_select "a", "MRBench"
      assert_select "a", "TutorBench"
      assert_select "a", "DrawEduMath"
    end
    assert_select "#origine", /Afrique de l’Ouest francophone/
    assert_select "#origine .button", count: 0
    assert_select "#exemple .bench-pair article", count: 2
    assert_select "#exemple .bench-retry h3", /après plusieurs explications/
    assert_select "#epreuves article", count: 6
    assert_select "#methode #bareme tbody tr", count: 8
    assert_select "#bareme tfoot td", "70/100"
    assert_select "#methode details", count: 3
    assert_select ".bench-feedback" do
      assert_select "h2#feedback-title + svg[aria-hidden=true]"
      assert_select "h2#feedback-title", "Améliorons KoniBench ensemble"
      assert_select "p", /critères d’évaluation/
      assert_select "p", /Afrique de l’Ouest/
      assert_select "a.button[href=?]", contact_path(source: "konibench"), /Contribuer à KoniBench/
    end
    assert_select "main > #methode + #resultats + .bench-feedback + #origine:last-child"
    assert_select "main", text: /Gemma|MEKA 1/, count: 0
    assert_select ".bench-chart tbody tr", count: 2
    assert_select ".bench-chart th[scope=row]", /Claude Sonnet 5\.5/
    assert_select ".bench-chart th[scope=row]", /GPT-5\.6/
    assert_select ".bench-count", "209 / 240"
    assert_select ".bench-count", "135 / 240"
    data = JSON.parse(Rails.public_path.join("lab/konibench-primary-v1.json").read)
    assert_equal "KoniBench Primary v1.0", data.fetch("benchmark")
    assert_equal [ "Claude Sonnet 5.5", "GPT-5.6" ], data.fetch("resultats").values.flatten.pluck("modele")
    assert_select "a[download][href='/lab/konibench-primary-v1.json']"
    assert_select "a[href=?]", contact_path(source: "konibench"), count: 1
    get contact_path(source: "konibench")
    assert_select "#contact_message_subject[value=?]", "KoniBench Primary v1.0"
  end

  test "the model page is empty and experts can browse the two openings" do
    get "/meca-1"
    assert_redirected_to meka_one_path
    get meka_one_path
    assert_response :success
    assert_select "title", /MEKA 1/
    assert_select "main", text: /\A\s*\z/
    get experts_path
    assert_response :success
    assert_select ".hero h1", /recrutons des experts pour entraîner nos IA éducatives/
    assert_select ".actions a[href='#offres']"
    assert_select "#offres .job-link", count: 2
    assert_select "form", count: 0
    ExpertApplication::POSITIONS.each do |position, opening|
      assert_select "#offres a[href=?]", expert_position_path(position) do
        assert_select "h3", opening.title
        assert_select ".job-meta", /Afrique de l’Ouest.*Français/m
      end
    end
    get expert_position_path("absent")
    assert_response :not_found
  end

  test "the teacher listing has the primary teaching form" do
    get expert_position_path("enseignant")
    assert_response :success
    assert_select "h1", "Enseignant du primaire"
    assert_select "#expert_application_position[value=enseignant]"
    assert_select "#expert_application_grades option[value=Terminale]", count: 0
    assert_select "form[action=?]", expert_applications_path(anchor: "candidature") do
      assert_select "input[type=email][required]"
      assert_select "input[type=tel][required]"
      assert_select "#expert_application_country option", count: 17
      assert_select "select[required][multiple]", count: 3
      assert_select "#expert_application_sectors option", count: 2
      assert_select "#expert_application_grades option[value=CP1]"
      assert_select "#expert_application_grades option[value=CI]"
      assert_select "input[type=checkbox], #expert_application_other_grade, #expert_application_other_subject, legend, p", count: 0
    end
  end

  test "all roles can browse the public site as visitors without losing their session" do
    paths = [ contact_path, root_path, lab_path, meka_one_path, konibench_path, experts_path,
              expert_position_path("enseignant"), expert_position_path("annotateur"), beta_path ]
    public_pages = paths.to_h do |path|
      get path
      assert_response :success
      [ login_path, logout_path, admin_root_path, expert_root_path ].each do |private_path|
        assert_select "a[href=?]", private_path, count: 0
      end
      [ path, css_select("body").first.to_html ]
    end

    %w[teacher admin viewer].each do |role|
      sign_in_as(role)
      destination = role == "teacher" ? expert_root_path : admin_root_path
      assert_redirected_to destination
      public_pages.each do |path, body|
        get path
        assert_response :success
        assert_equal body, css_select("body").first.to_html, "#{role} visiting #{path}"
      end
      get login_path
      assert_redirected_to destination
      delete logout_path
      assert_redirected_to root_path
      follow_redirect!
      assert_response :success
    end
  end

  test "signed-in users can submit public forms and see their confirmations" do
    sign_in_as("teacher")
    message = { name: "Awa", email: "awa@example.org", subject: "Projet école", body: "Un projet éducatif" }
    [
      [ contact_messages_path, { contact_message: message }, contact_path ],
      [ beta_signups_path, { beta_signup: beta_profile }, beta_path(anchor: "inscription") ],
      [ expert_applications_path, { expert_application: expert_profile }, expert_position_path("enseignant", anchor: "candidature") ]
    ].each do |path, attributes, confirmation|
      post path, params: attributes
      assert_redirected_to confirmation
      follow_redirect!
      assert_response :success
      assert_select "[role=status]", /Merci/
    end
    get admin_root_path
    assert_redirected_to expert_root_path
  end

  test "visitors can contact the team and only admins can read messages" do
    get contact_path
    assert_response :success
    assert_select "#contact p", /Une question sur nos modèles/
    assert_select "form[action=?]", contact_messages_path do
      assert_select "input[required]", count: 3
      assert_select "textarea[required]"
    end
    attributes = { name: "Awa Test", email: " Awa@example.org ", subject: "Projet école", body: "Un projet éducatif" }
    assert_difference "ContactMessage.count" do
      post contact_messages_path, params: { contact_message: attributes }
      assert_redirected_to contact_path
      follow_redirect!
      assert_select "[role=status]", /Merci/
      assert_select "form", count: 0
    end
    assert_equal "awa@example.org", ContactMessage.last.email
    %w[teacher viewer].each do |role|
      sign_in_as(role)
      get admin_contact_messages_path
      assert_redirected_to(role == "teacher" ? expert_root_path : admin_root_path)
      delete logout_path
    end
    sign_in_as("admin")
    get admin_contact_messages_path
    assert_response :success
    assert_select "details", /Un projet éducatif/
    assert_select "a[href=?]", "mailto:awa@example.org"
  end

  test "an invalid contact message can be corrected without losing the text" do
    assert_no_difference "ContactMessage.count" do
      post contact_messages_path, params: { contact_message: { name: "Awa", email: "invalid", subject: "  ", body: "Bonjour" } }
    end
    assert_response :unprocessable_entity
    assert_select "form [role=alert]"
    assert_select "textarea", "Bonjour"
  end

  def expert_profile
    { first_name: "Test", last_name: "Expert", email: "ExPert@example.org", experience: "Enseignante de CP",
      country: "BJ", phone: "+229 01 00 00 00 00", sectors: %w[Public Privé], grades: %w[CI CP],
      subjects: %w[Mathématiques Français] }
  end

  test "application stays private, does not grant access and can prefill an invitation" do
    attributes = expert_profile
    assert_no_difference "User.count" do
      assert_difference "ExpertApplication.count" do
        post expert_applications_path, params: { expert_application: attributes }
        assert_redirected_to expert_position_path("enseignant", anchor: "candidature")
        follow_redirect!
        assert_select "[role=status]", /Merci/
      end
      assert_no_difference "ExpertApplication.count" do
        post expert_applications_path, params: { expert_application: attributes.merge(last_name: "Autre", email: "expert@example.org") }
        assert_response :see_other
      end
    end
    candidate = ExpertApplication.find_by!(email: "expert@example.org")
    assert_equal "Test Expert", candidate.name
    assert_equal "+2290100000000", candidate.phone
    assert_equal attributes[:sectors], candidate.sectors
    assert_equal attributes[:grades], candidate.grades
    assert_equal attributes[:subjects], candidate.subjects
    sign_in_as("viewer")
    get admin_experts_path
    assert_response :success
    assert_not_includes response.body, candidate.experience
    assert_not_includes response.body, candidate.phone
    get new_admin_expert_path(application_id: candidate.id)
    assert_redirected_to admin_root_path
    sign_in_as("admin")
    get admin_experts_path
    assert_response :success
    assert_includes response.body, candidate.experience
    assert_includes response.body, candidate.phone
    assert_includes response.body, "Bénin"
    assert_includes response.body, "CI, CP"
    get new_admin_expert_path(application_id: candidate.id)
    assert_select "input[name=email][value=?]", candidate.email
    assert_select "input[name=name][value=?]", candidate.name
  end

  test "annotation has its own application and keeps one submission per address per opening" do
    get expert_position_path("annotateur")
    assert_response :success
    assert_select "h1", "Annotateur de données"
    assert_select "#expert_application_position[value=annotateur]"
    assert_select "select[multiple]", count: 0
    assert_select "a[href='#candidature']", /Postuler/
    profile = expert_profile.except(:sectors, :grades, :subjects).merge(position: "annotateur", experience: "Relecture de textes")
    post expert_applications_path, params: { expert_application: profile.merge(experience: "") }
    assert_response :unprocessable_entity
    assert_select "#expert_application_position[value=annotateur]"
    assert_select "[role=alert]", /expérience/
    assert_select "select[multiple]", count: 0
    ExpertApplication.create!(expert_profile)
    assert_difference "ExpertApplication.count", 1 do
      post expert_applications_path, params: { expert_application: profile }
      assert_redirected_to expert_position_path("annotateur", anchor: "candidature")
      follow_redirect!
      assert_select "[role=status]", /Merci/
      post expert_applications_path, params: { expert_application: profile.merge(experience: "Doublon", email: "expert@example.org") }
      assert_response :see_other
    end
    candidate = ExpertApplication.find_by!(position: "annotateur", email: "expert@example.org")
    assert_equal "Relecture de textes", candidate.experience
    assert_empty candidate.grades
    sign_in_as("admin")
    get admin_experts_path
    assert_select "summary", /Annotateur de données/
    assert_includes response.body, candidate.experience
  end

  test "only advertised positions and primary classes are accepted" do
    assert_no_difference "ExpertApplication.count" do
      post expert_applications_path, params: { expert_application: expert_profile.merge(position: "absent") }
      assert_response :not_found
      post expert_applications_path, params: { expert_application: expert_profile.merge(grades: %w[Terminale]) }
      assert_response :unprocessable_entity
    end
  end

  test "school labels are validated against the selected country and errors keep selections" do
    profile = expert_profile.merge(country: "CI", grades: %w[CI CP], subjects: %w[EDHC])
    assert_no_difference "ExpertApplication.count" do
      post expert_applications_path, params: { expert_application: profile }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /classe/
    assert_select "#expert_application_subjects option[selected][value=EDHC]"
    assert_select "option[selected][value=CI]"
    assert_difference "ExpertApplication.count" do
      post expert_applications_path, params: { expert_application: profile.merge(grades: %w[CP1 CP2]) }
    end
  end

  test "only listed classes and subjects are accepted" do
    profile = expert_profile.except(:grades, :subjects).merge(other_grade: "Classe unique", other_subject: "Fon")
    assert_no_difference "ExpertApplication.count" do
      post expert_applications_path, params: { expert_application: profile }
    end
    assert_response :unprocessable_entity
    %i[country first_name last_name sectors grades subjects phone].each do |key|
      assert_not ExpertApplication.new(expert_profile.except(key)).valid?, key.to_s
    end
    assert_not ExpertApplication.new(expert_profile.merge(country: "XX", grades: [], other_grade: "CP")).valid?
    assert_not ExpertApplication.new(expert_profile.merge(phone: "+225")).valid?
    assert_not ExpertApplication.new(expert_profile.merge(sectors: %w[Autre])).valid?
  end

  test "invalid application does not persist" do
    assert_no_difference "ExpertApplication.count" do
      post expert_applications_path, params: { expert_application: { email: "invalid", name: "Test", experience: " " } }
    end
    assert_response :unprocessable_entity
    assert_select "form [role=alert]"
  end

  test "applications received before the teaching profile still appear for administrators" do
    ExpertApplication.insert!({ name: "Ancienne candidature", email: "ancien@example.org", experience: "Classe de CE1" })
    sign_in_as("admin")
    get admin_experts_path
    assert_response :success
    assert_includes response.body, "Ancienne candidature"
    assert_includes response.body, "Classe de CE1"
  end

  def beta_profile
    { model_key: "meka-1", first_name: "Awa", email: " TestBeta@example.org ", phone: "+221 77 000 00 00", country: "SN",
      profiles: %w[Parent Éducateur], interests: "Les activités de lecture" }
  end

  test "beta signups are private, deduplicated and separate from expert applications" do
    get beta_path
    assert_response :success
    assert_select ".hero a[href='#inscription']"
    assert_select "form[action=?]", beta_signups_path(anchor: "inscription") do
      assert_select "#beta_signup_model_key[required] option[value='meka-1'][selected]", "MEKA 1"
      assert_select "input[type=email][required]"
      assert_select "input[type=tel][required]"
      assert_select "#beta_signup_first_name[required]"
      assert_select "#beta_signup_country option", count: 17
      assert_select "select[multiple][required] option", count: 3
      assert_select "textarea:not([required])"
    end
    assert_no_difference [ "User.count", "ExpertApplication.count" ] do
      assert_difference "BetaSignup.count", 1 do
        [ beta_profile, beta_profile.merge(email: "testbeta@example.org", first_name: "Autre") ].each do |profile|
          post beta_signups_path, params: { beta_signup: profile }
          assert_response :see_other
          assert_redirected_to beta_path(anchor: "inscription")
          follow_redirect!
          assert_select "[role=status]", /Merci.*MEKA 1/
          assert_select "form", count: 0
        end
      end
    end
    signup = BetaSignup.find_by!(email: "testbeta@example.org")
    assert_equal "meka-1", signup.model_key
    assert_equal "testbeta@example.org", signup.email
    assert_equal "Awa", signup.first_name
    assert_equal "+221770000000", signup.phone
    assert_equal "SN", signup.country
    assert_equal beta_profile[:profiles], signup.profiles
    assert_equal beta_profile[:interests], signup.interests
    sign_in_as("viewer")
    get admin_experts_path
    assert_not_includes response.body, signup.email
    assert_not_includes response.body, signup.phone
    assert_not_includes response.body, signup.interests
    delete logout_path
    sign_in_as("admin")
    get admin_experts_path
    assert_response :success
    assert_includes response.body, signup.email
    assert_includes response.body, signup.phone
    assert_includes response.body, signup.interests
    assert_select "summary", /MEKA 1 · Awa · testbeta@example.org/
    assert_includes response.body, "Parent, Éducateur"
    assert_includes response.body, "Sénégal"
  end

  test "beta profiles require valid contact information and one or more listed roles" do
    %i[model_key first_name email country phone profiles].each do |key|
      assert_not BetaSignup.new(beta_profile.except(key)).valid?, key.to_s
    end
    assert_not BetaSignup.new(beta_profile.merge(country: "XX")).valid?
    assert_not BetaSignup.new(beta_profile.merge(phone: "+221")).valid?
    assert_not BetaSignup.new(beta_profile.merge(profiles: %w[Parent Autre])).valid?
    assert BetaSignup.new(beta_profile.except(:interests).merge(profiles: %w[Étudiant])).valid?
  end

  test "email only signups remain readable" do
    BetaSignup.insert!({ email: "legacy-beta@example.org", model_key: "meka-1" })
    sign_in_as("admin")
    get admin_experts_path
    assert_response :success
    assert_includes response.body, "legacy-beta@example.org"
  end

  test "unavailable beta models are rejected without losing contact details" do
    assert_no_difference "BetaSignup.count" do
      post beta_signups_path, params: { beta_signup: beta_profile.merge(model_key: "unknown") }
    end
    assert_response :unprocessable_entity
    assert_select "form [role=alert]", /Choisissez un modèle disponible/
    assert_select "#beta_signup_first_name[value=Awa]"
  end

  test "invalid beta address can be corrected" do
    assert_no_difference "BetaSignup.count" do
      post beta_signups_path, params: { beta_signup: beta_profile.merge(email: "invalid") }
    end
    assert_response :unprocessable_entity
    assert_select "form [role=alert]"
    assert_select "input[type=email][value=invalid]"
    assert_select "#beta_signup_model_key option[selected]", "MEKA 1"
    assert_select "#beta_signup_profiles option[selected]", count: 2
  end
end
