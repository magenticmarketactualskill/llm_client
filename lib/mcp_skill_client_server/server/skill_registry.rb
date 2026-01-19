# frozen_string_literal: true

require "singleton"

module McpSkillClientServer
  module Server
    class SkillRegistry
      include Singleton

      def initialize
        @skills = {}
        @mutex = Mutex.new
      end

      # Register a skill that can be invoked by MCP clients
      # skill can be:
      # - A Skills::SkillDefinition
      # - A hash with :name, :description, :input_schema, and :handler
      # - An object responding to :name, :description, :input_schema, and :execute
      def register(skill)
        @mutex.synchronize do
          name = skill_name(skill)
          @skills[name] = skill
          McpSkillClientServer.logger.info("Registered skill: #{name}")
        end
      end

      def unregister(name)
        @mutex.synchronize do
          @skills.delete(name.to_s)
        end
      end

      def find(name)
        @mutex.synchronize { @skills[name.to_s] }
      end

      def all
        @mutex.synchronize { @skills.values.dup }
      end

      def clear
        @mutex.synchronize { @skills.clear }
      end

      # Returns tools in MCP format for tools/list response
      def to_mcp_tools
        @mutex.synchronize do
          @skills.map do |name, skill|
            {
              name: name,
              description: skill_description(skill),
              inputSchema: skill_input_schema(skill)
            }
          end
        end
      end

      # Execute a skill by name
      def execute(name, arguments = {}, context: {})
        skill = find(name)
        raise SkillNotFoundError, "Skill '#{name}' not found" unless skill

        log_execution(name, arguments, context) do
          case skill
          when Skills::SkillDefinition
            Skills::Executor.new(skill, arguments, user: context[:user]).call
          when Hash
            handler = skill[:handler] || skill["handler"]
            raise ExecutionError, "Skill '#{name}' has no handler" unless handler
            handler.call(arguments, context)
          else
            if skill.respond_to?(:execute)
              skill.execute(arguments, context: context)
            elsif skill.respond_to?(:call)
              skill.call(arguments)
            else
              raise ExecutionError, "Skill '#{name}' cannot be executed"
            end
          end
        end
      end

      private

      def skill_name(skill)
        case skill
        when Skills::SkillDefinition
          skill.slug
        when Hash
          skill[:name] || skill["name"]
        else
          skill.respond_to?(:name) ? skill.name : skill.to_s
        end.to_s
      end

      def skill_description(skill)
        case skill
        when Skills::SkillDefinition
          skill.description
        when Hash
          skill[:description] || skill["description"]
        else
          skill.respond_to?(:description) ? skill.description : nil
        end
      end

      def skill_input_schema(skill)
        case skill
        when Skills::SkillDefinition
          skill.input_schema
        when Hash
          skill[:input_schema] || skill[:inputSchema] || skill["inputSchema"] || {}
        else
          skill.respond_to?(:input_schema) ? skill.input_schema : {}
        end
      end

      def log_execution(name, arguments, context)
        logger = McpSkillClientServer.configuration.tool_call_logger
        result = nil
        error = nil

        begin
          result = yield
        rescue StandardError => e
          error = e.message
          raise
        ensure
          logger&.call(:inbound, name, arguments, result, error: error, user_id: context[:user_id])
        end

        result
      end
    end
  end
end
