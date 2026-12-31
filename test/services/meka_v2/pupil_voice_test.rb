require "test_helper"
require_relative "../../support/pupil_voice_helpers"

class PupilVoiceTest < ActiveSupport::TestCase
  include PupilVoiceHelpers
  Voice = MekaV2::Pupil::Voice

  test "only development enables a present local voice automatically, with a reversible override" do
    previous = ENV.delete("MEKA_LOCAL_TEXT_TTS")
    refute Voice.local_text_tts_enabled?
    with_local_text_tts(true) do
      assert Voice.local_text_tts_enabled?
      stub_const(Voice, :SAY, "/nonexistent/meka-voice") { refute Voice.local_text_tts_enabled? }
      with_local_text_tts(false) { refute Voice.local_text_tts_enabled? }
      assert Voice.local_text_tts_enabled?
    end
  ensure
    ENV["MEKA_LOCAL_TEXT_TTS"] = previous
  end

  test "SQL and the player agree on text, permission, missing data and isolated sounds" do
    direct = { "stimulus_id" => "t", "allow_direct_tts" => true }
    recorded = { "stimulus_id" => "s", "allow_direct_tts" => false }
    french = recorded.merge("transcript" => "Le bol est sur la table.")
    sound = direct.merge("stimulus_spec" => { "ipa" => "/ba/", "mode" => "spoken_source" })
    assert_nil Voice.transcript(sound)
    assert_equal "Dans le jardin.", Voice.transcript(french.merge("stimulus_spec" => { "studio_text" => "Dans le jardin." }))
    cases = [
      [[], false, false],
      [[{ "text" => "Instruction" }], false, false],
      [[direct.merge("text" => "Le ballon.")], false, false],
      [[{ "stimulus_id" => "i", "stimulus_spec" => { "allow_direct_tts" => true, "text" => "Le livre." } }], false, false],
      [[french], true, false],
      [[recorded.merge("stimulus_spec" => { "allow_direct_tts" => true, "studio_text" => "Le banc." })], true, false],
      [[{ "stimulus_id" => "t", "studio_text" => "La mangue." }], true, false],
      [[french.merge("allow_direct_tts" => "true")], true, false],
      [[recorded.merge("stimulus_spec" => { "transcript" => "Il dort." })], true, false],
      [[recorded.merge("transcript" => " \t", "text" => "Il court.")], true, false],
      [[sound], true, true],
      [[sound.merge("transcript" => "  \t\n")], true, true],
      [[sound.merge("text" => "\u00A0\u202F")], true, true],
      [[sound.merge("text" => "\u00A0/ba/\u202F")], true, true],
      [[sound.merge("stimulus_id" => "\u00A0")], false, false],
      [[direct.merge("stimulus_spec" => false)], true, true],
      [[direct.merge("stimulus_spec" => false, "text" => "Le banc.")], false, false],
      [[sound.merge("text" => " /ba/ ")], true, true],
      [[direct.merge("text" => ["a"])], true, true],
      [[direct.merge("text" => "é" * 4001)], true, true],
      [[french, sound], true, true]
    ]
    [false, true].each do |local|
      with_local_text_tts(local) do
        cases.each_with_index do |(specs, strict_blocked, local_blocked), row|
          expected = local ? local_blocked : strict_blocked
          exercise = Exercise.new(curriculum_unit: CurriculumUnit.new(subject: "READ"), speech_specs: specs)
          assert_equal expected, MekaV2::Pupil::Task.new(exercise).audio_blocked?, "Ruby, case #{row}, local=#{local}"
          assert_equal expected, blocked_by_sql?(specs), "SQL, case #{row}, local=#{local}"
        end
      end
    end
  end

  test "an empty or truncated WAV is not a playable clip" do
    header = "RIFF" + [40].pack("V") + "WAVEJUNK" + [1].pack("V") + "\0\0data"
    refute Voice.wav_with_samples?("")
    refute Voice.wav_with_samples?(header + [0].pack("V"))
    refute Voice.wav_with_samples?(header + [4].pack("V") + "\0\1")
    assert Voice.wav_with_samples?(header + [2].pack("V") + "\0\1")
  end

  private

  def blocked_by_sql?(specs)
    connection = ApplicationRecord.connection
    connection.select_value(<<~SQL)
      WITH curriculum_units(id, subject) AS (VALUES (1, 'READ'))
      SELECT #{Voice.blocked_sql}
      FROM (VALUES (1, #{connection.quote(specs.to_json)}::jsonb)) AS exercises(curriculum_unit_id, speech_specs)
    SQL
  end
end
