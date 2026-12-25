# frozen_string_literal: true

require "rails_helper"

RSpec.describe CachedRead do
  # The test environment uses a :null_store, so swap in a real store to exercise
  # actual read-through behaviour.
  let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:harness_class) do
    Class.new do
      include CachedRead

      attr_reader :calls

      def initialize
        @calls = 0
      end

      def run(fingerprint, *discriminators)
        cache_read("test/ns", fingerprint, *discriminators) do
          @calls += 1
          "value-#{@calls}"
        end
      end
    end
  end
  let(:harness) { harness_class.new }

  before { allow(Rails).to receive(:cache).and_return(memory_cache) }

  it "computes once and replays the cached value for identical calls" do
    expect(harness.run("fp-1", "a")).to eq("value-1")
    expect(harness.run("fp-1", "a")).to eq("value-1")
    expect(harness.calls).to eq(1)
  end

  context "with a changed fingerprint" do
    it "recomputes" do
      harness.run("fp-1", "a")
      harness.run("fp-2", "a")
      expect(harness.calls).to eq(2)
    end
  end

  context "with a changed discriminator" do
    it "recomputes" do
      harness.run("fp-1", "a")
      harness.run("fp-1", "b")
      expect(harness.calls).to eq(2)
    end
  end

  context "with a blank fingerprint" do
    it "bypasses the cache and recomputes every call" do
      harness.run(nil, "a")
      harness.run(nil, "a")
      expect(harness.calls).to eq(2)
    end
  end

  describe "skip_store_if" do
    let(:harness_class) do
      Class.new do
        include CachedRead

        attr_reader :calls

        def initialize
          @calls = 0
        end

        # Returns the literal "raw" for the first call so the predicate can match
        # it by value, mimicking a converter handing back its un-transformed input.
        def run(fingerprint)
          cache_read("test/ns", fingerprint, "a", skip_store_if: ->(result) { result == "raw" }) do
            @calls += 1
            @calls == 1 ? "raw" : "converted-#{@calls}"
          end
        end
      end
    end

    context "when the predicate matches the computed value" do
      it "returns the value but does not persist it" do
        expect(harness.run("fp-1")).to eq("raw")
        # Nothing was stored, so the next call recomputes (and now stores).
        expect(harness.run("fp-1")).to eq("converted-2")
        expect(harness.run("fp-1")).to eq("converted-2")
        expect(harness.calls).to eq(2)
      end
    end
  end

  context "with a result that is nil" do
    let(:harness_class) do
      Class.new do
        include CachedRead

        def run(&) = cache_read("test/ns", "fp-1", &)
      end
    end

    it "stores nothing and recomputes", :aggregate_failures do
      allow(memory_cache).to receive(:write).and_call_original

      expect(harness.run { nil }).to be_nil
      expect(memory_cache).not_to have_received(:write)
      expect(harness.run { "found" }).to eq("found")
    end
  end

  context "with an entry stored before a deploy changed or removed its class" do
    let(:harness_class) do
      Class.new do
        include CachedRead

        def run(&) = cache_read("test/ns", "fp-1", &)
      end
    end

    def stub_shape(*members) = stub_const("CachedShape", Data.define(*members))

    before do
      stub_shape(:price)
      harness.run { CachedShape.new(price: 1) }
      stub_shape(:price, :volume)
    end

    it "recomputes it and stores it again" do
      fresh = CachedShape.new(price: 1, volume: 2)

      expect(harness.run { fresh }).to eq(fresh)
      expect(harness.run { raise "computed again" }).to eq(fresh)
    end

    it "recomputes it once its class is gone" do
      hide_const("CachedShape")

      expect(harness.run { "fresh" }).to eq("fresh")
    end

    it "lets through a TypeError of the computation itself" do
      expect { harness.run { Integer(nil) } }.to raise_error(TypeError)
    end
  end
end
