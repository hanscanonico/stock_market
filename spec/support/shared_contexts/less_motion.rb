# frozen_string_literal: true

RSpec.shared_context "with less motion asked for" do
  before { ask_for_motion("reduce") }
  after { ask_for_motion("") }

  def ask_for_motion(value)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [{ name: "prefers-reduced-motion", value: }])
  end
end
