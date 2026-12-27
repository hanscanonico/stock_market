# frozen_string_literal: true

# RuboCop takes the topmost Gemfile for the project root, so in a worktree inside the main checkout
# it would also load that checkout's configuration, whose cops then replace the ones here.
RuboCop::ConfigFinder.project_root = File.expand_path("../..", __dir__)
