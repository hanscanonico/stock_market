# frozen_string_literal: true

module SentryJobWrapper
  # sentry-rails' ActiveJob wrapper calls the unconfigured client once Sentry.initialized? is stubbed. It is a
  # prepended module, so it can only be switched off per instance.
  def skip_sentry_job_wrapper(*job_classes)
    job_classes.each do |job_class|
      allow_any_instance_of(job_class).to receive(:already_supported_by_sentry_integration?).and_return(true)
    end
  end
end

RSpec.configure { |config| config.include SentryJobWrapper }
