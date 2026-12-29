# frozen_string_literal: true

# == Route Map (Updated 2026-12-28 23:44)
#
# Routes for application:
#                                   Prefix Verb     URI Pattern                                                                                       Controller#Action
#                         new_user_session GET      /users/sign_in(.:format)                                                                          users/sessions#new
#                             user_session POST     /users/sign_in(.:format)                                                                          users/sessions#create
#                     destroy_user_session DELETE   /users/sign_out(.:format)                                                                         users/sessions#destroy
#                        new_user_password GET      /users/password/new(.:format)                                                                     users/passwords#new
#                       edit_user_password GET      /users/password/edit(.:format)                                                                    users/passwords#edit
#                            user_password PATCH    /users/password(.:format)                                                                         users/passwords#update
#                                          PUT      /users/password(.:format)                                                                         users/passwords#update
#                                          POST     /users/password(.:format)                                                                         users/passwords#create
#                 cancel_user_registration GET      /users/cancel(.:format)                                                                           users/registrations#cancel
#                    new_user_registration GET      /users/sign_up(.:format)                                                                          users/registrations#new
#                   edit_user_registration GET      /users/edit(.:format)                                                                             users/registrations#edit
#                        user_registration PATCH    /users(.:format)                                                                                  users/registrations#update
#                                          PUT      /users(.:format)                                                                                  users/registrations#update
#                                          DELETE   /users(.:format)                                                                                  users/registrations#destroy
#                                          POST     /users(.:format)                                                                                  users/registrations#create
#                    new_user_confirmation GET      /users/confirmation/new(.:format)                                                                 users/confirmations#new
#                        user_confirmation GET      /users/confirmation(.:format)                                                                     users/confirmations#show
#                                          POST     /users/confirmation(.:format)                                                                     users/confirmations#create
#                          new_user_unlock GET      /users/unlock/new(.:format)                                                                       users/unlocks#new
#                              user_unlock GET      /users/unlock(.:format)                                                                           users/unlocks#show
#                                          POST     /users/unlock(.:format)                                                                           users/unlocks#create
#                                          GET      /piles/show/:id(.:format)                                                                         redirect(301, /piles/%{id}) {id: /\d+/}
#                                          GET      /piles/learn/:id(.:format)                                                                        redirect(301, /piles/%{id}) {id: /\d+/}
#                               piles_feed GET      /piles/feed(.:format)                                                                             redirect(301, /feeds/global.rss)
#                                          GET      /cards/show/:id(.:format)                                                                         redirect(301, /cards/%{id}) {id: /\d+/}
#                                          GET      /categories/show/:id(.:format)                                                                    redirect(301) {id: /\d+/}
#                                          GET      /accounts/user/:id(.:format)                                                                      redirect(301, /users/%{id}) {id: /\d+/}
#                                     user GET      /users/:id(.:format)                                                                              users#show
#                          user_preference PATCH    /user_preference(.:format)                                                                        user_preferences#update
#                                          PUT      /user_preference(.:format)                                                                        user_preferences#update
#                               two_factor GET      /two_factor(.:format)                                                                             two_factors#show
#                                          DELETE   /two_factor(.:format)                                                                             two_factors#destroy
#                                          POST     /two_factor(.:format)                                                                             two_factors#create
#                                   review GET      /review(.:format)                                                                                 reviews#show
#                                     root GET      /                                                                                                 info#index
#                       rails_health_check GET      /up(.:format)                                                                                     rails/health#show
#                             health_check GET      /health(.:format)                                                                                 health#show
#                    csp_violation_reports POST     /csp-violation-reports(.:format)                                                                  csp_violation_reports#create
#                                          GET      /robots.txt(.:format)                                                                             robots#show
#                                          GET      /sitemap.xml(.:format)                                                                            sitemap#sitemap {format: :xml}
#                             pwa_manifest GET      /manifest(.:format)                                                                               rails/pwa#manifest {format: :json}
#                             search_index GET      /search(.:format)                                                                                 search#index
#               getting_started_info_index GET      /info/getting_started(.:format)                                                                   info#getting_started
#                      learning_info_index GET      /info/learning(.:format)                                                                          info#learning
#                          help_info_index GET      /info/help(.:format)                                                                              info#help
#                         about_info_index GET      /info/about(.:format)                                                                             info#about
#                       history_info_index GET      /info/history(.:format)                                                                           info#history
#                       license_info_index GET      /info/license(.:format)                                                                           info#license
#                       privacy_info_index GET      /info/privacy(.:format)                                                                           info#privacy
#                    statistics_info_index GET      /info/statistics(.:format)                                                                        info#statistics
#                      error404_info_index GET      /info/error404(.:format)                                                                          info#error404
#                               info_index GET      /info(.:format)                                                                                   info#index
#                             global_feeds GET      /feeds/global(.:format)                                                                           feeds#global
#                           category_feeds GET      /feeds/category/:id(.:format)                                                                     feeds#category
#                                    feeds GET      /feeds(.:format)                                                                                  feeds#index
#             toggle_publish_category_type PATCH    /category_types/:id/toggle_publish(.:format)                                                      category_types#toggle_publish
#                           category_types GET      /category_types(.:format)                                                                         category_types#index
#                                          POST     /category_types(.:format)                                                                         category_types#create
#                        new_category_type GET      /category_types/new(.:format)                                                                     category_types#new
#                       edit_category_type GET      /category_types/:id/edit(.:format)                                                                category_types#edit
#                            category_type GET      /category_types/:id(.:format)                                                                     category_types#show
#                                          PATCH    /category_types/:id(.:format)                                                                     category_types#update
#                                          PUT      /category_types/:id(.:format)                                                                     category_types#update
#                                          DELETE   /category_types/:id(.:format)                                                                     category_types#destroy
#                  toggle_publish_category PATCH    /categories/:id/toggle_publish(.:format)                                                          categories#toggle_publish
#                           learn_category GET      /categories/:id/learn(.:format)                                                                   category_learning#learn
#                        practice_category GET      /categories/:id/practice(.:format)                                                                category_learning#practice
#                      learn_category_pile GET      /categories/:category_id/piles/:id/learn(.:format)                                                piles#learn
#                       sort_category_pile POST     /categories/:category_id/piles/:id/sort(.:format)                                                 piles#sort
#             toggle_publish_category_pile PATCH    /categories/:category_id/piles/:id/toggle_publish(.:format)                                       piles#toggle_publish
#         show_add_card_form_category_pile GET      /categories/:category_id/piles/:id/show_add_card_form(.:format)                                   piles#show_add_card_form
#      show_add_card_section_category_pile GET      /categories/:category_id/piles/:id/show_add_card_section(.:format)                                piles#show_add_card_section
#                 csv_import_category_pile POST     /categories/:category_id/piles/:id/csv_import(.:format)                                           piles#csv_import
#                 csv_export_category_pile GET|POST /categories/:category_id/piles/:id/csv_export(.:format)                                           piles#csv_export
#                 xml_import_category_pile POST     /categories/:category_id/piles/:id/xml_import(.:format)                                           piles#xml_import
#                 xml_export_category_pile GET|POST /categories/:category_id/piles/:id/xml_export(.:format)                                           piles#xml_export
#                json_import_category_pile POST     /categories/:category_id/piles/:id/json_import(.:format)                                          piles#json_import
#                json_export_category_pile GET|POST /categories/:category_id/piles/:id/json_export(.:format)                                          piles#json_export
#        toggle_publish_category_pile_card PATCH    /categories/:category_id/piles/:pile_id/cards/:id/toggle_publish(.:format)                        cards#toggle_publish
#               move_up_category_pile_card PATCH    /categories/:category_id/piles/:pile_id/cards/:id/move_up(.:format)                               cards#move_up
#             move_down_category_pile_card PATCH    /categories/:category_id/piles/:pile_id/cards/:id/move_down(.:format)                             cards#move_down
#                category_pile_card_review POST     /categories/:category_id/piles/:pile_id/cards/:card_id/review(.:format)                           card_reviews#create
#                      category_pile_cards GET      /categories/:category_id/piles/:pile_id/cards(.:format)                                           cards#index
#                                          POST     /categories/:category_id/piles/:pile_id/cards(.:format)                                           cards#create
#                   new_category_pile_card GET      /categories/:category_id/piles/:pile_id/cards/new(.:format)                                       cards#new
#                  edit_category_pile_card GET      /categories/:category_id/piles/:pile_id/cards/:id/edit(.:format)                                  cards#edit
#                       category_pile_card GET      /categories/:category_id/piles/:pile_id/cards/:id(.:format)                                       cards#show
#                                          PATCH    /categories/:category_id/piles/:pile_id/cards/:id(.:format)                                       cards#update
#                                          PUT      /categories/:category_id/piles/:pile_id/cards/:id(.:format)                                       cards#update
#                                          DELETE   /categories/:category_id/piles/:pile_id/cards/:id(.:format)                                       cards#destroy
#                           category_piles GET      /categories/:category_id/piles(.:format)                                                          piles#index
#                                          POST     /categories/:category_id/piles(.:format)                                                          piles#create
#                        new_category_pile GET      /categories/:category_id/piles/new(.:format)                                                      piles#new
#                       edit_category_pile GET      /categories/:category_id/piles/:id/edit(.:format)                                                 piles#edit
#                            category_pile GET      /categories/:category_id/piles/:id(.:format)                                                      piles#show
#                                          PATCH    /categories/:category_id/piles/:id(.:format)                                                      piles#update
#                                          PUT      /categories/:category_id/piles/:id(.:format)                                                      piles#update
#                                          DELETE   /categories/:category_id/piles/:id(.:format)                                                      piles#destroy
#                               categories GET      /categories(.:format)                                                                             categories#index
#                                          POST     /categories(.:format)                                                                             categories#create
#                             new_category GET      /categories/new(.:format)                                                                         categories#new
#                            edit_category GET      /categories/:id/edit(.:format)                                                                    categories#edit
#                                 category GET      /categories/:id(.:format)                                                                         categories#show
#                                          PATCH    /categories/:id(.:format)                                                                         categories#update
#                                          PUT      /categories/:id(.:format)                                                                         categories#update
#                                          DELETE   /categories/:id(.:format)                                                                         categories#destroy
#                                     pile GET      /piles/:id(.:format)                                                                              piles#show
#                                     card GET      /cards/:id(.:format)                                                                              cards#show
#                    rails_error_dashboard          /admin/errors                                                                                     RailsErrorDashboard::Engine
#                               admin_root GET      /admin(.:format)                                                                                  admin/admin#index
#                       admin_site_setting PATCH    /admin/site_setting(.:format)                                                                     admin/site_settings#update
#                                          PUT      /admin/site_setting(.:format)                                                                     admin/site_settings#update
#                           admin_api_keys GET      /admin/api_keys(.:format)                                                                         admin/api_keys#index
#                                          POST     /admin/api_keys(.:format)                                                                         admin/api_keys#create
#                            admin_api_key DELETE   /admin/api_keys/:id(.:format)                                                                     admin/api_keys#destroy
#                   admin_yjit_performance GET      /admin/yjit_performance(.:format)                                                                 admin/admin#yjit_performance
#                        admin_maintenance GET      /admin/maintenance(.:format)                                                                      admin/admin#maintenance
#               admin_run_maintenance_task POST     /admin/maintenance/run(.:format)                                                                  admin/admin#run_maintenance_task
#                   admin_maintenance_logs GET      /admin/maintenance/logs(.:format)                                                                 admin/admin#maintenance_logs
#                       admin_truncate_log POST     /admin/maintenance/logs/truncate(.:format)                                                        admin/admin#truncate_log
#                         admin_delete_log DELETE   /admin/maintenance/logs/delete(.:format)                                                          admin/admin#delete_log
#                  toggle_admin_admin_user PATCH    /admin/users/:id/toggle_admin(.:format)                                                           admin/users#toggle_admin
#                              admin_users GET      /admin/users(.:format)                                                                            admin/users#index
#                               admin_user GET      /admin/users/:id(.:format)                                                                        admin/users#show
#                                          PATCH    /admin/users/:id(.:format)                                                                        admin/users#update
#                                          PUT      /admin/users/:id(.:format)                                                                        admin/users#update
#                                          DELETE   /admin/users/:id(.:format)                                                                        admin/users#destroy
#                                                   /*path(.:format)                                                                                  info#error404
#         turbo_recede_historical_location GET      /recede_historical_location(.:format)                                                             turbo/native/navigation#recede
#         turbo_resume_historical_location GET      /resume_historical_location(.:format)                                                             turbo/native/navigation#resume
#        turbo_refresh_historical_location GET      /refresh_historical_location(.:format)                                                            turbo/native/navigation#refresh
#            rails_postmark_inbound_emails POST     /rails/action_mailbox/postmark/inbound_emails(.:format)                                           action_mailbox/ingresses/postmark/inbound_emails#create
#               rails_relay_inbound_emails POST     /rails/action_mailbox/relay/inbound_emails(.:format)                                              action_mailbox/ingresses/relay/inbound_emails#create
#            rails_sendgrid_inbound_emails POST     /rails/action_mailbox/sendgrid/inbound_emails(.:format)                                           action_mailbox/ingresses/sendgrid/inbound_emails#create
#      rails_mandrill_inbound_health_check GET      /rails/action_mailbox/mandrill/inbound_emails(.:format)                                           action_mailbox/ingresses/mandrill/inbound_emails#health_check
#            rails_mandrill_inbound_emails POST     /rails/action_mailbox/mandrill/inbound_emails(.:format)                                           action_mailbox/ingresses/mandrill/inbound_emails#create
#             rails_mailgun_inbound_emails POST     /rails/action_mailbox/mailgun/inbound_emails/mime(.:format)                                       action_mailbox/ingresses/mailgun/inbound_emails#create
#           rails_conductor_inbound_emails GET      /rails/conductor/action_mailbox/inbound_emails(.:format)                                          rails/conductor/action_mailbox/inbound_emails#index
#                                          POST     /rails/conductor/action_mailbox/inbound_emails(.:format)                                          rails/conductor/action_mailbox/inbound_emails#create
#        new_rails_conductor_inbound_email GET      /rails/conductor/action_mailbox/inbound_emails/new(.:format)                                      rails/conductor/action_mailbox/inbound_emails#new
#            rails_conductor_inbound_email GET      /rails/conductor/action_mailbox/inbound_emails/:id(.:format)                                      rails/conductor/action_mailbox/inbound_emails#show
# new_rails_conductor_inbound_email_source GET      /rails/conductor/action_mailbox/inbound_emails/sources/new(.:format)                              rails/conductor/action_mailbox/inbound_emails/sources#new
#    rails_conductor_inbound_email_sources POST     /rails/conductor/action_mailbox/inbound_emails/sources(.:format)                                  rails/conductor/action_mailbox/inbound_emails/sources#create
#    rails_conductor_inbound_email_reroute POST     /rails/conductor/action_mailbox/:inbound_email_id/reroute(.:format)                               rails/conductor/action_mailbox/reroutes#create
# rails_conductor_inbound_email_incinerate POST     /rails/conductor/action_mailbox/:inbound_email_id/incinerate(.:format)                            rails/conductor/action_mailbox/incinerates#create
#                       rails_service_blob GET      /rails/active_storage/blobs/redirect/:signed_id/*filename(.:format)                               active_storage/blobs/redirect#show
#                 rails_service_blob_proxy GET      /rails/active_storage/blobs/proxy/:signed_id/*filename(.:format)                                  active_storage/blobs/proxy#show
#                                          GET      /rails/active_storage/blobs/:signed_id/*filename(.:format)                                        active_storage/blobs/redirect#show
#                rails_blob_representation GET      /rails/active_storage/representations/redirect/:signed_blob_id/:variation_key/*filename(.:format) active_storage/representations/redirect#show
#          rails_blob_representation_proxy GET      /rails/active_storage/representations/proxy/:signed_blob_id/:variation_key/*filename(.:format)    active_storage/representations/proxy#show
#                                          GET      /rails/active_storage/representations/:signed_blob_id/:variation_key/*filename(.:format)          active_storage/representations/redirect#show
#                       rails_disk_service GET      /rails/active_storage/disk/:encoded_key/*filename(.:format)                                       active_storage/disk#show
#                update_rails_disk_service PUT      /rails/active_storage/disk/:encoded_token(.:format)                                               active_storage/disk#update
#                     rails_direct_uploads POST     /rails/active_storage/direct_uploads(.:format)                                                    active_storage/direct_uploads#create
#
# Routes for RailsErrorDashboard::Engine:
#                              Prefix Verb URI Pattern                                    Controller#Action
#                                root GET  /                                              rails_error_dashboard/errors#overview
#                            overview GET  /overview(.:format)                            rails_error_dashboard/errors#overview
#                            settings GET  /settings(.:format)                            rails_error_dashboard/errors#settings
#                              health GET  /health(.:format)                              rails_error_dashboard/health#show
#                              locale POST /locale(.:format)                              rails_error_dashboard/locales#create
#                             webhook POST /webhooks/:provider(.:format)                  rails_error_dashboard/webhooks#receive
#                       resolve_error POST /errors/:id/resolve(.:format)                  rails_error_dashboard/errors#resolve
#                        assign_error POST /errors/:id/assign(.:format)                   rails_error_dashboard/errors#assign
#                      unassign_error POST /errors/:id/unassign(.:format)                 rails_error_dashboard/errors#unassign
#               update_priority_error POST /errors/:id/update_priority(.:format)          rails_error_dashboard/errors#update_priority
#                        snooze_error POST /errors/:id/snooze(.:format)                   rails_error_dashboard/errors#snooze
#                      unsnooze_error POST /errors/:id/unsnooze(.:format)                 rails_error_dashboard/errors#unsnooze
#                          mute_error POST /errors/:id/mute(.:format)                     rails_error_dashboard/errors#mute
#                        unmute_error POST /errors/:id/unmute(.:format)                   rails_error_dashboard/errors#unmute
#                 update_status_error POST /errors/:id/update_status(.:format)            rails_error_dashboard/errors#update_status
#                  create_issue_error POST /errors/:id/create_issue(.:format)             rails_error_dashboard/errors#create_issue
#                    link_issue_error POST /errors/:id/link_issue(.:format)               rails_error_dashboard/errors#link_issue
#                       ai_help_error POST /errors/:id/ai_help(.:format)                  rails_error_dashboard/errors#ai_help
#                    analytics_errors GET  /errors/analytics(.:format)                    rails_error_dashboard/errors#analytics
#                 live_streams_errors GET  /errors/live_streams(.:format)                 rails_error_dashboard/errors#live_streams
#          platform_comparison_errors GET  /errors/platform_comparison(.:format)          rails_error_dashboard/errors#platform_comparison
#                  correlation_errors GET  /errors/correlation(.:format)                  rails_error_dashboard/errors#correlation
#                 deprecations_errors GET  /errors/deprecations(.:format)                 rails_error_dashboard/errors#deprecations
#           n_plus_one_summary_errors GET  /errors/n_plus_one_summary(.:format)           rails_error_dashboard/errors#n_plus_one_summary
#         cache_health_summary_errors GET  /errors/cache_health_summary(.:format)         rails_error_dashboard/errors#cache_health_summary
#           job_health_summary_errors GET  /errors/job_health_summary(.:format)           rails_error_dashboard/errors#job_health_summary
#      database_health_summary_errors GET  /errors/database_health_summary(.:format)      rails_error_dashboard/errors#database_health_summary
#         swallowed_exceptions_errors GET  /errors/swallowed_exceptions(.:format)         rails_error_dashboard/errors#swallowed_exceptions
#          rack_attack_summary_errors GET  /errors/rack_attack_summary(.:format)          rails_error_dashboard/errors#rack_attack_summary
#         missing_translations_errors GET  /errors/missing_translations(.:format)         rails_error_dashboard/errors#missing_translations
#                  boot_errors_errors GET  /errors/boot_errors(.:format)                  rails_error_dashboard/errors#boot_errors
#   actioncable_health_summary_errors GET  /errors/actioncable_health_summary(.:format)   rails_error_dashboard/errors#actioncable_health_summary
# activestorage_health_summary_errors GET  /errors/activestorage_health_summary(.:format) rails_error_dashboard/errors#activestorage_health_summary
#           llm_health_summary_errors GET  /errors/llm_health_summary(.:format)           rails_error_dashboard/errors#llm_health_summary
#                     releases_errors GET  /errors/releases(.:format)                     rails_error_dashboard/errors#releases
#                       storms_errors GET  /errors/storms(.:format)                       rails_error_dashboard/errors#storms
#                  user_impact_errors GET  /errors/user_impact(.:format)                  rails_error_dashboard/errors#user_impact
#             diagnostic_dumps_errors GET  /errors/diagnostic_dumps(.:format)             rails_error_dashboard/errors#diagnostic_dumps
#       create_diagnostic_dump_errors POST /errors/create_diagnostic_dump(.:format)       rails_error_dashboard/errors#create_diagnostic_dump
#              enable_coverage_errors POST /errors/enable_coverage(.:format)              rails_error_dashboard/errors#enable_coverage
#             disable_coverage_errors POST /errors/disable_coverage(.:format)             rails_error_dashboard/errors#disable_coverage
#                 batch_action_errors POST /errors/batch_action(.:format)                 rails_error_dashboard/errors#batch_action
#                   test_error_errors POST /errors/test_error(.:format)                   rails_error_dashboard/errors#test_error
#                              errors GET  /errors(.:format)                              rails_error_dashboard/errors#index
#                               error GET  /errors/:id(.:format)                          rails_error_dashboard/errors#show

Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: "users/sessions",
    passwords: "users/passwords",
    registrations: "users/registrations",
    confirmations: "users/confirmations",
    unlocks: "users/unlocks",
  }

  # Addresses of the old site, so that bookmarks and links keep working. The ids are the same.
  old_id = { id: /\d+/ }
  get "piles/show/:id", to: redirect("/piles/%{id}"), constraints: old_id
  get "piles/learn/:id", to: redirect("/piles/%{id}"), constraints: old_id
  get "piles/feed", to: redirect("/feeds/global.rss")
  get "cards/show/:id", to: redirect("/cards/%{id}"), constraints: old_id
  get "categories/show/:id", constraints: old_id,
    to: redirect { |params, request| request.path.end_with?(".rss") ? "/feeds/category/#{params[:id]}.rss" : "/categories/#{params[:id]}" }
  get "accounts/user/:id", to: redirect("/users/%{id}"), constraints: old_id

  resources :users, only: :show
  resource :user_preference, only: :update
  resource :two_factor, only: %i[show create destroy]

  resource :review, only: :show

  root "info#index"

  get "up", to: "rails/health#show", as: :rails_health_check
  get "health", to: "health#show", as: :health_check
  post "csp-violation-reports", to: "csp_violation_reports#create"
  get "robots.txt", to: "robots#show", format: :text
  get "sitemap.xml", to: "sitemap#sitemap", defaults: { format: :xml }
  get "manifest", to: "rails/pwa#manifest", defaults: { format: :json }, as: :pwa_manifest

  resources :search, only: [ :index ], controller: "search"

  resources :info, only: [ :index ] do
    collection do
      get :getting_started, to: "info#getting_started"
      get :learning, to: "info#learning"
      get :help, to: "info#help"
      get :about, to: "info#about"
      get :history, to: "info#history"
      get :license, to: "info#license"
      get :privacy, to: "info#privacy"
      get :statistics, to: "info#statistics"
      get :error404, to: "info#error404"
    end
  end

  resources :feeds, only: [ :index ] do
    collection do
      get :global, to: "feeds#global"
      get "category/:id", to: "feeds#category", as: :category
    end
  end

  resources :category_types do
    member do
      patch :toggle_publish, to: "category_types#toggle_publish"
    end
  end

  resources :categories do
    member do
      patch :toggle_publish, to: "categories#toggle_publish"
      get :learn, to: "category_learning#learn"
      get :practice, to: "category_learning#practice"
    end

    resources :piles do
      member do
        get :learn, to: "piles#learn"
        post :sort, to: "piles#sort"
        patch :toggle_publish, to: "piles#toggle_publish"
        get :show_add_card_form, to: "piles#show_add_card_form"
        get :show_add_card_section, to: "piles#show_add_card_section"
        post :csv_import, to: "piles#csv_import"
        match :csv_export, to: "piles#csv_export", via: [ :get, :post ]
        post :xml_import, to: "piles#xml_import"
        match :xml_export, to: "piles#xml_export", via: [ :get, :post ]
        post :json_import, to: "piles#json_import"
        match :json_export, to: "piles#json_export", via: [ :get, :post ]
      end

      resources :cards do
        member do
          patch :toggle_publish, to: "cards#toggle_publish"
          patch :move_up, to: "cards#move_up"
          patch :move_down, to: "cards#move_down"
        end
        resource :review, only: :create, controller: "card_reviews"
      end
    end
  end

  # Stable public resource URLs used by feeds, sitemaps, and external links.
  resources :piles, only: [ :show ]
  resources :cards, only: [ :show ]

  # Recorded errors, for admins only (config/initializers/rails_error_dashboard.rb).
  mount RailsErrorDashboard::Engine => "/admin/errors"

  namespace :admin do
    root to: "admin#index"
    resource :site_setting, only: :update
    resources :api_keys, only: %i[index create destroy]
    get "yjit_performance", to: "admin#yjit_performance"

    get "maintenance", to: "admin#maintenance"
    post "maintenance/run", to: "admin#run_maintenance_task", as: :run_maintenance_task
    get "maintenance/logs", to: "admin#maintenance_logs", as: :maintenance_logs
    post "maintenance/logs/truncate", to: "admin#truncate_log", as: :truncate_log
    delete "maintenance/logs/delete", to: "admin#delete_log", as: :delete_log

    resources :users, only: [ :index, :show, :update, :destroy ] do
      member do
        patch :toggle_admin, to: "users#toggle_admin"
      end
    end
  end

  # Rails adds its own routes under /rails (such as image uploads) after these, so leave them alone.
  match "*path", to: "info#error404", via: :all, constraints: ->(request) { !request.path.start_with?("/rails/") }
end
