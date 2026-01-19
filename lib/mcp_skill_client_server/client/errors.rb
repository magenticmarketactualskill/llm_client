# frozen_string_literal: true

module McpSkillClientServer
  module Client
    class Error < McpSkillClientServer::Error; end
    class ConnectionError < Error; end
    class NotConnectedError < Error; end
    class TimeoutError < Error; end
    class ToolNotFoundError < Error; end

    class RpcError < Error
      attr_reader :code

      def initialize(code, message)
        @code = code
        super(message)
      end
    end
  end
end
