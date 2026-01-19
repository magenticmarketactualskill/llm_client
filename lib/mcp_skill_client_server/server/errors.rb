# frozen_string_literal: true

module McpSkillClientServer
  module Server
    class Error < McpSkillClientServer::Error; end
    class InvalidRequestError < Error; end
    class MethodNotFoundError < Error; end
    class SkillNotFoundError < Error; end
    class ExecutionError < Error; end
  end
end
