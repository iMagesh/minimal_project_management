Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "projects#index"

  resources :users, only: %i[index new create show]

  resources :projects do
    collection do
      get :lookup
    end
    resources :tasks, only: %i[show create update destroy] do
      resources :comments, only: %i[create destroy]
    end
  end
end
