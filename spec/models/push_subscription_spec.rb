# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushSubscription do
  include ActiveSupport::Testing::TimeHelpers

  def refusal(error, answer) = error.new(instance_double(answer, body: ""), "fcm.googleapis.com")

  it "accepts the push services of the browsers alone", :aggregate_failures do
    ["https://fcm.googleapis.com/fcm/send/a:b", "https://jmt17.google.com/fcm/send/a", "https://web.push.apple.com/a",
     "https://api.eu.push.apple.com/a", "https://updates.push.services.mozilla.com/wpush/v2/a", "https://wns2-par02p.notify.windows.com/w/?token=a"].each do |endpoint|
      expect(build(:push_subscription, endpoint: endpoint)).to be_valid
    end
    ["http://fcm.googleapis.com/a", "https://localhost/a", "https://fcm.googleapis.com:8080/a", "https://10.0.0.1/a",
     "https://me@fcm.googleapis.com/a", "https://fcm.googleapis.com.example.org/a", "https://evilnotify.windows.com/a",
     "ftp://web.push.apple.com/a", "https://evilpush.apple.com/a", "https://fcm.googleapis.com/a b", "https://fcm.googleapis.com/%zz", "not an address", "", nil].each do |endpoint|
      expect(build(:push_subscription, endpoint: endpoint)).not_to be_valid
    end
  end

  it "refuses keys no browser makes", :aggregate_failures do
    expect(build(:push_subscription, p256dh: "short")).not_to be_valid
    expect(build(:push_subscription, auth: "#{'a' * 22}\nmore")).not_to be_valid
  end

  it "refuses keys that look right but would make every notification fail", :aggregate_failures do
    expect(build(:push_subscription, p256dh: "B#{'A' * 86}")).not_to be_valid
    expect(build(:push_subscription, auth: "#{'A' * 21}B")).not_to be_valid
  end

  it "forgets a user's oldest devices", :aggregate_failures do
    stub_const("#{described_class}::MOST_PER_USER", 2)
    user = create(:user)
    other = create(:push_subscription)
    devices = create_list(:push_subscription, 3, user: user)

    expect(described_class.all).to contain_exactly(other, *devices.last(2))
  end

  it "sends an encrypted message to the device", :aggregate_failures do
    device = create(:push_subscription)
    answer = Net::HTTPCreated.new("1.1", "201", "Created")
    http = instance_double(Net::HTTP, :use_ssl= => true, :ssl_timeout= => 5, :open_timeout= => 5, :read_timeout= => 10)
    allow(Net::HTTP).to receive(:new).with("fcm.googleapis.com", 443).and_return(http)
    allow(http).to receive(:request).and_return(answer)

    device.deliver(title: "KO", body: "Rose to $70.00", path: "/instruments/KO")
    expect(http).to have_received(:request) do |request|
      expect(request.path).to eq(URI(device.endpoint).path)
      expect(request.to_hash).to include("content-encoding" => ["aes128gcm"], "ttl" => ["43200"], "urgency" => ["high"])
      expect(request.body).not_to include("Rose to $70.00")
    end
  end

  it "asks the push service to drop a message once it is worthless", :aggregate_failures do
    freeze_time
    allow(WebPush).to receive(:payload_send)
    device = create(:push_subscription)
    device.deliver(title: "SPY", before: 12.minutes.from_now)

    expect(WebPush).to have_received(:payload_send).with(hash_including(ttl: 720, message: { title: "SPY" }.to_json))
  end

  it "sends nothing once the message is worthless" do
    freeze_time
    allow(WebPush).to receive(:payload_send)
    [Time.current, 1.second.ago].each { |past| create(:push_subscription).deliver(title: "SPY", before: past) }

    expect(WebPush).not_to have_received(:payload_send)
  end

  it "forgets a device that is gone, and no other", :aggregate_failures do
    gone, unknown, refused = create_list(:push_subscription, 3)
    answers = { gone => refusal(WebPush::ExpiredSubscription, Net::HTTPGone),
                unknown => refusal(WebPush::InvalidSubscription, Net::HTTPNotFound),
                refused => refusal(WebPush::Unauthorized, Net::HTTPForbidden) }
    allow(WebPush).to receive(:payload_send) { |endpoint:, **| raise answers.find { |device, _| device.endpoint == endpoint }.last }

    [gone, unknown].each { |device| device.deliver(title: "KO") }
    expect { refused.deliver(title: "KO") }.to raise_error(WebPush::Unauthorized)
    expect(described_class.all).to eq([refused])
  end
end
