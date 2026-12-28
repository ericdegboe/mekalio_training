# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  /\A(?:tour|turn)\z/, :speech_specs, :resolved_variant,
  :job_application, :edit, :beta_signup, :contact_message, :passw, :invitation, :nickname, :gestures, :answer, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc
]
