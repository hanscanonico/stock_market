# frozen_string_literal: true

# Pagy initializer file (43.x)
# See https://ddnexus.github.io/pagy/toolbox/configuration/options/

Pagy::OPTIONS[:limit]            = 25   # items per page
Pagy::OPTIONS[:client_limit]     = 100  # max items per page
Pagy::OPTIONS[:limit_key]        = "items" # URL param name for limit (keeps backward compat)
Pagy::OPTIONS[:available_limits] = [25, 50, 100] # available page sizes for the selector

Pagy::OPTIONS.freeze
