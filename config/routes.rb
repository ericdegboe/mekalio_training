Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "lab#show"

  get "/blog", to: "lab#blog", as: :blog
  get "/blog/:slug", to: "lab#article", as: :article
  get "/meka-1", to: "lab#model", as: :meka_one
  get "/meca-1", to: redirect("/meka-1")
  get "/konibench/experience", to: redirect("/konibench"), as: :konibench_experience
  get "/konibench", to: "lab#konibench", as: :konibench
  get "/mekabench", to: redirect("/konibench")
  get "/lab/mekabench-primary-v1.json", to: redirect("/lab/konibench-primary-v1.json")
  get "/experts", to: "lab#experts", as: :experts
  get "/experts/:position", to: "lab#expert_position", as: :expert_position
  post "/candidatures", to: "lab#apply", as: :job_applications
  get "/beta", to: "lab#beta", as: :beta
  post "/beta", to: "lab#join_beta", as: :beta_signups
  get "/contact", to: "lab#contact", as: :contact
  post "/contact", to: "lab#create_contact_message", as: :contact_messages
  get "/lab", to: "lab#show", as: :lab

  get "/login", to: "sessions#new", as: :login
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy", as: :logout

  namespace :eleve do
    root "home#show"
    get "connexion", to: "access#new", as: :login
    post "connexion", to: "access#create"
    get "inscription", to: "access#register", as: :registration
    post "inscription", to: "access#signup"
    delete "deconnexion", to: "access#destroy", as: :logout
    get "parent", to: "parents#show", as: :parent
    post "parent/acces", to: "parents#unlock", as: :parent_access
    post "profils", to: "parents#create", as: :profiles
    patch "profils/:id", to: "parents#update", as: :profile
    post "profils/:id/ouvrir", to: "home#select", as: :select_profile
    post "classe", to: "home#change_grade", as: :active_grade
    post "apparence", to: "home#theme", as: :theme
    get "visuels/:slug", to: "assets#show", as: :artwork, constraints: { slug: /[a-z0-9-]+/ }
    resources :units, path: "unites", only: :show do
      member do
        post :start, path: "commencer"
        get :practice, path: "exercices"
        post :answer, path: "repondre"
        post :advance, path: "continuer"
        post :gesture, path: "manipuler"
        get "ecouter/:slot", action: :stimulus, as: :stimulus, constraints: { slot: /[0-9]+/ }
        get "exemples/:exemple/ecouter/:slot", action: :example_audio, as: :example_audio,
          constraints: { exemple: /[1-9][0-9]*/, slot: /[0-9]+/ }
      end
    end
  end

  namespace :admin do
    root to: "catalogue#overview"
    if Rails.env.local?
      get "supports(/:id)", to: "support_pilots#show", as: :support_pilot
      post "supports/:id", to: "support_pilots#show"
    end
    namespace :konibench do
      resources :banks, only: :index
      resources :scenarios, only: %i[index show]
      resources :runs, only: %i[index show]
      resources :executions, only: %i[index show]
      resources :blind_reviews, only: %i[index show update]
    end
    namespace :research, path: "experiments" do
      root to: "hypotheses#index"
      resources :hypotheses, except: :destroy
      resources :runs, :conversations, only: %i[index show]
      resources :datasets, only: %i[index show] do
        resources :items, only: :show
      end
    end
    get "classes/:grade", to: "catalogue#classroom", as: :class
    get "graphe", to: "catalogue#knowledge", as: :knowledge
    get "svg", to: "svg_library#index"
    get "catalogue/synthese", to: "catalogue#overview", as: :catalogue_overview
    get "catalogue/validations", to: "catalogue#validations", as: :catalogue_validations
    get "lecteurs/:id", to: "readers#show", as: :sealed_reader, format: false
    get "maquettes/:id/:card", to: "readers#unit_drawing", as: :sealed_unit_drawing, format: false,
      constraints: { card: /[a-z]+/ }
    get "planches/:id", to: "readers#drawing", as: :sealed_drawing, format: false
    get "bibliotheque-svg", to: "svg_library#index", as: :svg_library
    get "bibliotheque-svg/3d-satinee", to: "svg_library#satin", as: :satin_library
    get "bibliotheque-svg/3d-satinee/:slug", to: "svg_library#satin_show", as: :satin_asset,
      constraints: { slug: /[a-z0-9-]+/ }
    get "bibliotheque-svg/3d-satinee/:slug/image", to: "svg_library#satin_image", as: :satin_asset_image, format: false,
      constraints: { slug: /[a-z0-9-]+/ }
    get "bibliotheque-svg/:id", to: "svg_library#show", as: :svg_asset, constraints: { id: /[0-9a-f]{64}/ }
    get "bibliotheque-svg/:id/image", to: "svg_library#image", as: :svg_asset_image, format: false,
      constraints: { id: /[0-9a-f]{64}/ }
    get "sources/:sha256/page/:page", to: "sources#show", as: :source_page, format: false,
      constraints: { sha256: /[a-f0-9]{64}/, page: /[1-9][0-9]{0,4}/ }
    get "catalogue", to: "catalogue#index", as: :catalogue
    get "catalogue/:kind/:id", to: "catalogue#show", as: :record
    patch "catalogue/:kind/:id", to: "catalogue#update"
    post "lexique", to: "catalogue#create", as: :lexicon
    resources :job_applications, only: %i[index update]
    resources :contact_messages, only: :index, path: "messages"
    resources :publications, except: :show do
      get :preview, on: :member
    end
    resources :publication_credits, path: "publications/gestion/:kind", only: %i[index create update destroy],
      constraints: { kind: /auteurs|categories/ }
  end
end
