# frozen_string_literal: true

require "json"

module McpSkillClientServer
  module Server
    class RequestHandler
      MCP_PROTOCOL_VERSION = "2024-11-05"

      attr_reader :client_info, :initialized

      def initialize
        @client_info = nil
        @initialized = false
      end

      def handle(message)
        request = parse_request(message)
        return error_response(nil, -32700, "Parse error") unless request

        method = request[:method]
        params = request[:params] || {}
        id = request[:id]

        # Handle notifications (no id)
        return nil if id.nil? && !method.start_with?("$/")

        result = dispatch(method, params)
        success_response(id, result)
      rescue InvalidRequestError => e
        error_response(request&.dig(:id), -32600, e.message)
      rescue MethodNotFoundError => e
        error_response(request&.dig(:id), -32601, e.message)
      rescue SkillNotFoundError => e
        error_response(request&.dig(:id), -32602, e.message)
      rescue ExecutionError => e
        error_response(request&.dig(:id), -32603, e.message)
      rescue StandardError => e
        McpSkillClientServer.logger.error("MCP Server error: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
        error_response(request&.dig(:id), -32603, "Internal error: #{e.message}")
      end

      private

      def parse_request(message)
        data = message.is_a?(String) ? JSON.parse(message, symbolize_names: true) : message
        raise InvalidRequestError, "Invalid JSON-RPC request" unless data[:jsonrpc] == "2.0"
        data
      rescue JSON::ParserError
        nil
      end

      def dispatch(method, params)
        case method
        when "initialize"
          handle_initialize(params)
        when "initialized"
          handle_initialized
        when "tools/list"
          handle_tools_list
        when "tools/call"
          handle_tools_call(params)
        when "resources/list"
          handle_resources_list
        when "prompts/list"
          handle_prompts_list
        when "ping"
          handle_ping
        else
          raise MethodNotFoundError, "Method '#{method}' not found"
        end
      end

      def handle_initialize(params)
        @client_info = params[:clientInfo]
        client_version = params[:protocolVersion]

        McpSkillClientServer.logger.info("MCP client connecting: #{@client_info&.dig(:name)} (protocol: #{client_version})")

        {
          protocolVersion: MCP_PROTOCOL_VERSION,
          capabilities: {
            tools: { listChanged: true },
            resources: { subscribe: false, listChanged: false },
            prompts: { listChanged: false }
          },
          serverInfo: McpSkillClientServer.configuration.mcp_server_info
        }
      end

      def handle_initialized
        @initialized = true
        McpSkillClientServer.logger.info("MCP connection initialized with #{@client_info&.dig(:name)}")
        nil
      end

      def handle_tools_list
        { tools: SkillRegistry.instance.to_mcp_tools }
      end

      def handle_tools_call(params)
        name = params[:name]
        arguments = params[:arguments] || {}

        raise InvalidRequestError, "Tool name required" unless name

        result = SkillRegistry.instance.execute(name, arguments)

        {
          content: [
            {
              type: "text",
              text: result.is_a?(String) ? result : result.to_json
            }
          ]
        }
      end

      def handle_resources_list
        { resources: [] }
      end

      def handle_prompts_list
        { prompts: [] }
      end

      def handle_ping
        {}
      end

      def success_response(id, result)
        {
          jsonrpc: "2.0",
          id: id,
          result: result
        }.to_json
      end

      def error_response(id, code, message)
        {
          jsonrpc: "2.0",
          id: id,
          error: {
            code: code,
            message: message
          }
        }.to_json
      end
    end
  end
end
