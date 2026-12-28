require "active_support/testing/constant_stubbing"

module PupilVoiceHelpers
  include ActiveSupport::Testing::ConstantStubbing

  TEXT_UNITS = %w[R-CI-C01 R-CI-C02 R-CI-C03 R-CI-L01 R-CI-L02 R-CI-L03 R-CI-L04 R-CI-T03 R-CI-T05
    R-CP2-C01 R-CE1-C09 R-CE2-C07].freeze
  PHONEME_UNITS = %w[R-CI-D04 R-CI-D05 R-CI-P01 R-CI-P02 R-CI-P03 R-CI-P04 R-CI-P05 R-CI-P06
    R-CI-P07 R-CI-P08 R-CI-P09 R-CI-P10].freeze

  def with_local_text_tts(enabled, &block)
    previous = ENV["MEKA_LOCAL_TEXT_TTS"]
    ENV["MEKA_LOCAL_TEXT_TTS"] = enabled ? "1" : "0"
    # Exercise the catalogue on non-macOS CI too. Real playback tests require say.
    if enabled && !File.executable?(MekaV2::Pupil::Voice::SAY)
      stub_const(MekaV2::Pupil::Voice, :SAY, "/usr/bin/false", &block)
    else
      yield
    end
  ensure
    ENV["MEKA_LOCAL_TEXT_TTS"] = previous
  end
end
