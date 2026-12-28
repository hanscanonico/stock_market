# frozen_string_literal: true

# Loading these whole took half of each start and a third of its memory, for the little that is used of them. Name
# Anthropic inside methods only: in the body of a class, it would load at the start again.
autoload :Anthropic, "anthropic"
[Stripe, TZInfo].each { |library| Rails.application.config.eager_load_namespaces.delete(library) }
