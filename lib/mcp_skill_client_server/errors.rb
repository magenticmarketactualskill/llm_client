# frozen_string_literal: true

module McpSkillClientServer
  # Base error class for all McpSkillClientServer errors
  class Error < StandardError; end

  # Configuration errors
  class ConfigurationError < Error; end

  # Raised when a required callback is not configured
  class CallbackNotConfiguredError < ConfigurationError
    def initialize(callback_name)
      super("Required callback '#{callback_name}' is not configured. Set it via McpSkillClientServer.configure")
    end
  end
end
