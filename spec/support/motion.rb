# frozen_string_literal: true

# The browser asks for less motion, except in the examples about movement, which take :motion.
module Motion
  def allow_motion(value)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [{ name: "prefers-reduced-motion", value: }])
  end
end

RSpec.configure do |config|
  config.include Motion, :motion
  config.before(:each, :motion) { allow_motion("no-preference") }
  config.after(:each, :motion) { allow_motion("") }
end
