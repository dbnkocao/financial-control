Rails.application.routes.draw do
  resource :registration, only: %i[ new create ]
  resource :session, only: %i[ new create destroy ]
  resource :profile, only: %i[ show destroy ]
  resources :passwords, param: :token, only: %i[ new create edit update ]
  resources :email_confirmations, param: :token, only: %i[ new create edit update ]

  resources :accounts, only: %i[ index new create edit update destroy ]
  resources :import_formats, only: %i[ index new create edit update destroy ] do
    member { post :preview }
  end
  resources :categories, only: %i[ index new create edit update destroy ]
  resources :imports, only: %i[ index new create show destroy ]
  namespace :notifications do
    resource :bulk_reading, only: :create
  end
  resources :notifications, only: [] do
    resource :reading, only: :create, module: :notifications
  end
  resources :transactions, only: %i[ index update destroy ]
  resources :category_rules, only: %i[ index edit update destroy ]
  resources :reports, only: %i[ index show ], param: :month, constraints: { month: /\d{4}-(0[1-9]|1[0-2])/ }
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  mount MissionControl::Jobs::Engine, at: "/jobs" if Rails.env.development?

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "latest_reports#show"
end
