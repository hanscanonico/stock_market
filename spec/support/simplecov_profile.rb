# frozen_string_literal: true

# Shared by spec_helper.rb and bin/coverage-collate. Not in lib/: it loads before Rails boots,
# and a plain constant in lib/ (a Zeitwerk autoload path) trips eager loading.
SIMPLECOV_PROFILE = proc do
  enable_coverage :branch
  skip "/spec/"
  skip "/config/"
  skip "/vendor/"

  group "Services", "app/services"
  group "Presenters", "app/presenters"
  group "Jobs", "app/jobs"
end
