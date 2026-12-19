Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "lab#show"

  get "/blog", to: "lab#blog", as: :blog
  get "/blog/:slug", to: "lab#article", as: :article
  get "/blog/:slug/couverture", to: "lab#cover", as: :article_cover
  get "/meka-1", to: "lab#model", as: :meka_one
  get "/meca-1", to: redirect("/meka-1")
  get "/konibench/experience", to: redirect("/konibench"), as: :konibench_experience
  get "/konibench", to: "lab#konibench", as: :konibench
  get "/mekabench", to: redirect("/konibench")
  get "/lab/mekabench-primary-v1.json", to: redirect("/lab/konibench-primary-v1.json")
  get "/experts", to: "lab#experts", as: :experts
  get "/experts/:position", to: "lab#expert_position", as: :expert_position
  post "/candidatures", to: "lab#apply", as: :expert_applications
  get "/beta", to: "lab#beta", as: :beta
  post "/beta", to: "lab#join_beta", as: :beta_signups
  get "/contact", to: "lab#contact", as: :contact
  post "/contact", to: "lab#create_contact_message", as: :contact_messages
  get "/lab", to: "lab#show", as: :lab

  get "/login", to: "sessions#new", as: :login
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy", as: :logout

  get "/invitations/:token", to: "invitations#show", as: :invitation
  patch "/invitations/:token", to: "invitations#update"

  namespace :ci, path: "app" do
    root to: "portal#index"
    get "inscription", to: "portal#register"
    post "familles", to: "portal#signup"
    post "connexion", to: "portal#login"
    post "deconnexion", to: "portal#logout"
    get "parent", to: "portal#parent"
    post "parent", to: "portal#unlock"
    get "journal", to: "journal#index"
    post "enfants", to: "portal#create_child"
    get "enfants/:id", to: "lessons#show", as: :child
    patch "enfants/:id/classe", to: "portal#set_grade", as: :grade
    get "enfants/:id/programme/:unit/pratique", to: "lessons#practice"
    post "enfants/:id/programme/:unit/pratique", to: "lessons#practice_answer"
    get "enfants/:id/programme/:unit", to: "lessons#check"
    post "enfants/:id/programme/:unit", to: "lessons#check_answer"
    get "enfants/:id/programme", to: "lessons#programme"
    get "enfants/:id/parcours", to: "lessons#overview"
    scope "enfants/:id/:subject", constraints: { subject: /maths|lecture|pensee/ } do
      get "/", to: "lessons#current"
      post "reponse", to: "lessons#answer"
      post "atelier", to: "lessons#observe"
      post "reviser", to: "lessons#review"
    end
  end

  namespace :admin do
    get "journal-ci", to: "ci_journal#index", as: :ci_journal
    root to: "overview#index"
    resources :publications, except: :show do
      get :preview, on: :member
    end
    resources :publication_credits, path: "publications/gestion/:kind", only: %i[index create update destroy],
      constraints: { kind: /auteurs|categories/ }
    get "/catalogue/connaissances", to: "catalogue#knowledge", as: :knowledge
    get "/catalogue", to: "catalogue#index", as: :catalogue
    resources :notions, only: %i[show]
    resources :exercises, only: %i[index show]
    resources :scenes, only: %i[index show], param: :key
    resources :dialogues, only: %i[index show]
    resources :datasets, only: %i[index show]
    resources :training_runs, only: %i[index show]
    resources :models, only: %i[index show] do
      member do
        get "predictions/:prediction_id", action: :prediction, as: :prediction
        post :decide
      end
    end
    resources :duels, only: %i[index show] do
      post :complete, on: :member
    end
    get "/benchmarks", to: "benchmarks#index", as: :benchmarks
    get "/benchmarks/blind_calibration", to: "benchmarks#blind_calibration", as: :benchmark_blind_calibration
    resources :missions, only: %i[index new create show] do
      member do
        post :assign
      end
      collection do
        get :export_reviews
      end
    end
    resources :experts, only: %i[index new create]
    resources :contact_messages, only: :index, path: "messages"
    get "/sync", to: "sync#index", as: :sync
    post "/sync/upload", to: "sync#upload", as: :sync_upload
    post "/sync/rotate_token", to: "sync#rotate_token", as: :sync_rotate_token
  end

  namespace :expert do
    root to: "missions#index"
    resources :missions, only: %i[index show] do
      member do
        post :submit_review
      end
    end
    get "/history", to: "missions#history", as: :history
    get "/guidelines", to: "missions#guidelines", as: :guidelines
  end

  namespace :api do
    namespace :v1 do
      post "/sync/import", to: "sync#import"
      get "/sync/export_reviews", to: "sync#export_reviews"
    end
  end
end
