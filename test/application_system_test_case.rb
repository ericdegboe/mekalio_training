require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # The internal admin is desktop-only. Pupil screens have their own viewport checks.
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 960 ]
end
