# Pin npm packages by running ./bin/importmap

pin "application"
pin "eleve"
pin "@hotwired/turbo-rails", to: "turbo.min.js"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin_all_from "app/javascript/controllers", under: "controllers"
pin_all_from "app/javascript/meka_renderers", under: "meka_renderers", preload: false
pin "mekalio_tools_svg"
pin "mekalio_scenes"
pin "mekalio_ui"
pin "knowledge_space"
pin "knowledge_map"
