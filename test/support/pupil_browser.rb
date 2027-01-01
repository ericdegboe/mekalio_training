# frozen_string_literal: true

module PupilBrowser
  # Default to the review surface. The old dark palette remains testable
  # explicitly without duplicating every browser journey in the usual run.
  def browser_themes = ENV["MEKA_BOTH_THEMES"] == "1" ? %w[light dark] : %w[light]
end
