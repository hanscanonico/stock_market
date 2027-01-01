# frozen_string_literal: true

require "rails_helper"

RSpec.describe "config/initializers/sentry.rb" do
  let(:solid_queue_config) { Rails.application.config.solid_queue }
  let(:events) { Sentry.get_current_client.transport.events.grep(Sentry::ErrorEvent) }
  let(:transactions) { Sentry.get_current_client.transport.events.grep(Sentry::TransactionEvent) }
  let(:thread_error) do
    raise ActiveRecord::ConnectionNotEstablished, "queue database unreachable"
  rescue ActiveRecord::ConnectionNotEstablished => e
    e
  end

  around do |example|
    default_handler = solid_queue_config.on_thread_error
    example.run
  ensure
    Sentry.close if Sentry.initialized?
    solid_queue_config.on_thread_error = default_handler
  end

  before do
    Jobs::ThreadErrorReportService::REPORTED_AT.clear
    stub_const("ENV", ENV.to_h.merge("SENTRY_DSN" => "http://public@sentry.invalid/1", "GIT_COMMIT_SHA" => "abc123"))
    allow(Sentry).to receive(:init).and_wrap_original do |init, &configure|
      init.call do |config|
        configure.call(config)
        config.enabled_environments = [Rails.env]
        config.transport.transport_class = Sentry::DummyTransport
        config.background_worker_threads = 0
      end
    end
    load Rails.root.join("config/initializers/sentry.rb")
  end

  it "sends a Solid Queue thread error to Sentry" do
    solid_queue_config.on_thread_error.call(thread_error)

    expect(events.size).to eq(1)
    expect(events.first.exception.values.last.type).to eq("ActiveRecord::ConnectionNotEstablished")
  end

  it "names the commit that an error comes from, and counts no request", :aggregate_failures do
    Sentry.capture_message("Broken page")

    expect(events.sole.release).to eq("abc123")
    expect(Sentry.session_flusher).to be_nil
  end

  def report_from(address, **)
    Sentry.with_scope do |scope|
      scope.set_rack_env(Rack::MockRequest.env_for(address, **))
      Sentry.capture_message("Broken page")
    end
    events.sole.request
  end

  it "sends no address of a private path, which holds its token", :aggregate_failures do
    expect(report_from("https://vantage-ledger.com/unsubscribe/news/the-token").url).to eq("https://vantage-ledger.com/unsubscribe")
    expect(report_from("https://vantage-ledger.com/contest/me?token=the-token").to_h.to_s).not_to include("the-token")
  end

  it "keeps a private path out of the breadcrumbs" do
    Sentry.add_breadcrumb(Sentry::Breadcrumb.new(category: "process_action.action_controller",
                                                 data: { path: "/unsubscribe/news/the-token", status: 200 }))
    Sentry.capture_message("Broken page")
    expect(events.sole.breadcrumbs.to_h.to_s).not_to include("the-token")
  end

  it "sends neither a nickname, nor a contest's name, nor picks" do
    form = "contest_player[nickname]=Grandma&contest_player[asset_ids][]=12&contest[name]=Sunday+lunch"
    sent = { :method => "POST", :input => form, "CONTENT_TYPE" => "application/x-www-form-urlencoded" }
    request = report_from("https://vantage-ledger.com/contest/join", **sent)
    expect(request.to_h.to_s).not_to include("Grandma", "Sunday", "12")
  end

  context "with a request to a push service and another one" do
    let(:server) { TCPServer.new("127.0.0.1", 0) }

    before { stub_const("PushSubscription::ADDRESS", %r{/device-token\z}) }

    after { server.close }

    def answer_requests
      Thread.new do
        while (client = server.accept)
          client.readpartial(4096)
          client.write("HTTP/1.1 201 Created\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
          client.close
        end
      rescue IOError, SystemCallError
        nil
      end
    end

    def request_both
      answer_requests
      %w[device-token elsewhere].each { |path| Net::HTTP.post(URI("http://127.0.0.1:#{server.addr[1]}/#{path}"), "") }
    end

    it "leaves the device's address out of what it sends", :aggregate_failures do
      transaction = Sentry.start_transaction(name: "job", sampled: true)
      Sentry.get_current_scope.set_span(transaction)
      request_both
      Sentry.capture_message("after")
      transaction.finish

      sent = [events.sole, transactions.sole].map { |event| event.to_h.to_json }
      expect(sent).to all(include("/elsewhere"))
      expect(sent.join).not_to include("device-token")
    end
  end

  it "sends no argument of a job, such as the link of an account's email" do
    expect(Sentry.configuration.data_collection.queues).to be(false)
  end

  it "keeps Sentry off Rails.error, which repeats request errors the middleware already sent" do
    expect(Sentry.configuration.rails.register_error_subscriber).to be(false)
  end
end
