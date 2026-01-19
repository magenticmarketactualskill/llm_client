# frozen_string_literal: true

require "faye/websocket"
require "json"

module McpSkillClientServer
  module Server
    class WebSocketServer
      attr_reader :port, :host, :connections

      def initialize(port: nil, host: nil)
        @port = port || McpSkillClientServer.configuration.server_port
        @host = host || McpSkillClientServer.configuration.server_host
        @connections = {}
        @mutex = Mutex.new
      end

      # Rack middleware for WebSocket upgrade
      def call(env)
        if Faye::WebSocket.websocket?(env)
          handle_websocket(env)
        else
          # Not a WebSocket request
          [400, { "Content-Type" => "text/plain" }, ["WebSocket connections only"]]
        end
      end

      # Start standalone server (for non-Rack environments)
      def start
        require "rack"
        require "thin"

        McpSkillClientServer.logger.info("Starting MCP WebSocket server on #{@host}:#{@port}")

        Rack::Handler::Thin.run(self, Host: @host, Port: @port) do |server|
          server.ssl = false
        end
      end

      private

      def handle_websocket(env)
        ws = Faye::WebSocket.new(env)
        connection_id = SecureRandom.uuid
        handler = RequestHandler.new

        @mutex.synchronize do
          @connections[connection_id] = { ws: ws, handler: handler }
        end

        McpSkillClientServer.logger.info("MCP client connected: #{connection_id}")

        ws.on :message do |event|
          begin
            response = handler.handle(event.data)
            ws.send(response) if response
          rescue StandardError => e
            McpSkillClientServer.logger.error("Error handling message: #{e.message}")
            error_response = {
              jsonrpc: "2.0",
              id: nil,
              error: { code: -32603, message: e.message }
            }.to_json
            ws.send(error_response)
          end
        end

        ws.on :close do |event|
          @mutex.synchronize { @connections.delete(connection_id) }
          McpSkillClientServer.logger.info("MCP client disconnected: #{connection_id} (code: #{event.code})")
        end

        ws.on :error do |event|
          McpSkillClientServer.logger.error("WebSocket error for #{connection_id}: #{event.message}")
        end

        # Return async Rack response
        ws.rack_response
      end

      def broadcast(message)
        @mutex.synchronize do
          @connections.each do |id, conn|
            conn[:ws].send(message.to_json)
          rescue StandardError => e
            McpSkillClientServer.logger.error("Failed to send to #{id}: #{e.message}")
          end
        end
      end

      def notify_tools_changed
        broadcast({
          jsonrpc: "2.0",
          method: "notifications/tools/list_changed"
        })
      end
    end
  end
end
