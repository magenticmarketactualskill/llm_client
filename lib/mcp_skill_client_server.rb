# frozen_string_literal: true

require_relative "mcp_skill_client_server/version"
require_relative "mcp_skill_client_server/errors"
require_relative "mcp_skill_client_server/configuration"

# MCP Client
require_relative "mcp_skill_client_server/client/errors"
require_relative "mcp_skill_client_server/client/tool_definition"
require_relative "mcp_skill_client_server/client/web_socket_client"
require_relative "mcp_skill_client_server/client/connection_manager"
require_relative "mcp_skill_client_server/client/tool_aggregator"

# MCP Server
require_relative "mcp_skill_client_server/server/errors"
require_relative "mcp_skill_client_server/server/skill_registry"
require_relative "mcp_skill_client_server/server/request_handler"
require_relative "mcp_skill_client_server/server/web_socket_server"

# Skills
require_relative "mcp_skill_client_server/skills/errors"
require_relative "mcp_skill_client_server/skills/skill_definition"
require_relative "mcp_skill_client_server/skills/executor"
require_relative "mcp_skill_client_server/skills/importer"
require_relative "mcp_skill_client_server/skills/exporter"
require_relative "mcp_skill_client_server/skills/bulk_exporter"

# LLM
require_relative "mcp_skill_client_server/llm/errors"
require_relative "mcp_skill_client_server/llm/response"
require_relative "mcp_skill_client_server/llm/schema_validator"
require_relative "mcp_skill_client_server/llm/base_client"
require_relative "mcp_skill_client_server/llm/claude_client"
require_relative "mcp_skill_client_server/llm/ollama_client"
require_relative "mcp_skill_client_server/llm/router"

# Providers
require_relative "mcp_skill_client_server/providers/provider"
require_relative "mcp_skill_client_server/providers/base"
require_relative "mcp_skill_client_server/providers/anthropic"
require_relative "mcp_skill_client_server/providers/openai"
require_relative "mcp_skill_client_server/providers/ollama"
require_relative "mcp_skill_client_server/providers/openrouter"
require_relative "mcp_skill_client_server/providers/custom"

module McpSkillClientServer
  # Convenience method to get a configured tool aggregator
  def self.tool_aggregator(user_id: nil)
    Client::ToolAggregator.new(user_id: user_id)
  end

  # Convenience method to execute a skill
  def self.execute_skill(skill_or_slug, params = {}, user: nil)
    skill = case skill_or_slug
            when Skills::SkillDefinition
              skill_or_slug
            when String, Symbol
              finder = configuration.skill_finder
              raise CallbackNotConfiguredError, "skill_finder" unless finder
              finder.call(skill_or_slug.to_s, user: user)
            else
              raise ArgumentError, "Expected SkillDefinition or slug string"
            end

    Skills::Executor.new(skill, params, user: user).call
  end

  # Convenience method to route an LLM request
  def self.llm_request(task, prompt, schema: nil, timeout: nil)
    Llm::Router.route(task, prompt, schema: schema, timeout: timeout)
  end

  # Start the MCP server
  def self.start_server(port: 8080, host: "0.0.0.0")
    Server::WebSocketServer.new(port: port, host: host).start
  end
end
