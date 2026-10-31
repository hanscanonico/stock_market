# frozen_string_literal: true

# The including context defines perform_with_retries, which re-raises the job's final error.
RSpec.shared_examples "a transient failure" do
  it "is retried up to the attempt limit before failing for good" do
    expect { perform_with_retries }.to raise_error(PriceSources::FetchError)
    expect(price_source.requests.size).to eq(AssetSyncJob::MAX_IMPORT_ATTEMPTS)
  end

  it "records a single failed attempt, on the last try" do
    expect { perform_with_retries }.to raise_error(PriceSources::FetchError)
    expect(AssetSyncAttempt.sole).to have_attributes(
      status: "failed", attempt_number: AssetSyncJob::MAX_IMPORT_ATTEMPTS
    )
  end
end
