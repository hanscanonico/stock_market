# frozen_string_literal: true

# Shared SimpleCov configuration, evaluated both by spec_helper.rb (full local/CI
# coverage runs) and bin/coverage-collate (CI's sharded-coverage merge step) so the
# two never drift apart. Lives under spec/support (not lib/) because it's required
# directly via require_relative before Rails boots, and lib/ is a Zeitwerk autoload
# path here — a plain constant assignment there trips eager loading.
SIMPLECOV_PROFILE = proc do
  enable_coverage :branch
  add_filter "/spec/"
  add_filter "/config/"
  add_filter "/vendor/"

  add_group "Services", "app/services"
  add_group "Presenters", "app/presenters"
  add_group "Jobs", "app/jobs"
end
