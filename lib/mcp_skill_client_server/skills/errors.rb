# frozen_string_literal: true

module McpSkillClientServer
  module Skills
    class Error < McpSkillClientServer::Error; end
    class MissingParameterError < Error; end
    class InvalidWorkflowError < Error; end
    class ExecutionError < Error; end
    class InvalidFormatError < Error; end
  end
end
