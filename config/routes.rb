Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "sessions#home"

  get "/login", to: "sessions#new", as: :login
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy", as: :logout

  get "/invitations/:token", to: "invitations#show", as: :invitation
  patch "/invitations/:token", to: "invitations#update"

  namespace :admin do
    root to: "overview#index"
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
    resources :missions, only: %i[index new create show] do
      member do
        post :assign
      end
      collection do
        get :export_reviews
      end
    end
    resources :experts, only: %i[index new create]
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
