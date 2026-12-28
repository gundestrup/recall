# Pin npm packages by running ./bin/importmap

pin "application"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
# The editor. rich_text_controller.js loads it on the pages that have one.
pin "@rails/actiontext", to: "actiontext.esm.js", preload: false
pin "trix", preload: false
