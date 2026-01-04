# frozen_string_literal: true

# Pagy initializer file (9.x)
# Customize only what you really need but notice that the core Pagy works also without any of the following lines.
# Should you just cherry pick part of this file, please maintain the require-order of the extras

# Pagy DEFAULT Variables
# See https://ddnexus.github.io/pagy/docs/api/pagy#variables
Pagy::DEFAULT[:limit] = 25 # items per page
Pagy::DEFAULT[:limit_max] = 100 # max items per page
# Pagy::DEFAULT[:size]  = [1,4,4,1]                       # nav bar links
# Pagy::DEFAULT[:page_param] = :page                      # page param name
# Pagy::DEFAULT[:params] = {}                             # additional params
# Pagy::DEFAULT[:fragment] = '#fragment'                  # fragment string
# Pagy::DEFAULT[:link_extra] = 'data-remote="true"'       # extra attributes for links
# Pagy::DEFAULT[:anchor_string] = 'data-remote="true"'    # deprecated alias
# Pagy::DEFAULT[:i18n_key] = 'pagy.item_name'             # i18n key
# Pagy::DEFAULT[:cycle] = false                           # cycle through pages

# Extras
# See https://ddnexus.github.io/pagy/docs/extras

# Frontend Extras

# Add nav, nav_js and combo_nav_js helpers and responsive templates for Bootstrap, Bulma, Foundation and Semantic
# Extras also provide label and button helpers for page, prev, next and special links
# See https://ddnexus.github.io/pagy/docs/extras/navs
# require 'pagy/extras/navs'

# Limit extra: Allow the client to request a custom number of items per page
# See https://ddnexus.github.io/pagy/docs/extras/limit
require "pagy/extras/limit"
Pagy::DEFAULT[:limit_param] = :items # param name for limit
Pagy::DEFAULT[:limit_extra] = [25, 50, 100] # available page sizes

# Backend Extras

# Array extra: Paginate arrays efficiently, avoiding expensive array-wrapping and without overriding
# See https://ddnexus.github.io/pagy/docs/extras/array
require "pagy/extras/array"

# Overflow extra: Allow for easy handling of overflowing pages
# See https://ddnexus.github.io/pagy/docs/extras/overflow
# Pagy::DEFAULT[:overflow] = :empty_page    # other options: :last_page and :exception

# Support for I18n
# See https://ddnexus.github.io/pagy/docs/api/frontend#i18n
# require 'pagy/extras/i18n'

# Enable additional frontend helpers
# See https://ddnexus.github.io/pagy/docs/api/frontend
# Pagy::DEFAULT[:steps] = false                           # default false, set to true to enable fast_page_path
