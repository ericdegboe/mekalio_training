module Ci::ServiceSupport
  Response = Data.define(:body, :code)

  def child_for_test
    family = Ci::Family.create!(email: "ci-#{SecureRandom.hex(6)}@example.test",
      password: "un-mot-de-passe-test", consented_at: Time.current)
    family.children.create!(nickname: "Personne privée", avatar: 2)
  end

  # Override the HTTP boundary only: the actual payload construction, safety
  # checks, records, history and fallback are exercised even on failed requests.
  def tutor_with(body: nil, code: 200, &transport)
    body ||= JSON.generate(message: { content: "Écoute le prénom dans la phrase." })
    Class.new(Ci::Tutor) do
      define_method(:transmit) do |raw|
        transport ? transport.call(raw) : Response.new(body, code.to_s)
      end
      private :transmit
    end
  end

  def task
    Ci::Path.new(@child, "lecture").current
  end

  def answer(value, tutor: tutor_with, **params)
    Ci::Answer.new(@child, "lecture", tutor: tutor).call(turn: task[:turn], answer: value, **params)
  end
end
