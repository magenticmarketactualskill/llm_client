#!/usr/bin/env ruby
# frozen_string_literal: true

# Ralph Wiggum Mode - Autonomous Claude Code Runner
# "(chuckles) I'm in danger"
#
# Runs Claude Code in an autonomous loop until task completion.
# Named after the persistence-over-perfection methodology.

require "fileutils"
require "json"
require "optparse"

class RalphWiggum
  RUNSPACE_DIR = File.expand_path("~/Documents/RunSpace")
  GITHUB_REPO = "https://github.com/magenticmarketactualskill"
  PID_FILE = File.expand_path("~/.ralph_wiggum.pid")
  LOG_FILE = File.expand_path("~/.ralph_wiggum.log")
  CONFIG_FILE = File.expand_path("~/.ralph_wiggum.json")

  CLAUDE_SETTINGS = {
    "permissions" => {
      "allow" => [
        "Bash(npm install:*)",
        "Bash(npm run:*)",
        "Bash(bundle:*)",
        "Bash(rails:*)",
        "Bash(rake:*)",
        "Bash(rspec:*)",
        "Bash(ruby:*)",
        "Bash(git:*)",
        "Bash(gh:*)",
        "Bash(mkdir:*)",
        "Bash(mv:*)",
        "Bash(cp:*)",
        "Bash(rm:*)",
        "Bash(ls:*)",
        "Bash(cat:*)",
        "Bash(echo:*)",
        "Bash(touch:*)",
        "Bash(chmod:*)",
        "Bash(cd:*)",
        "Read",
        "Write",
        "Edit",
        "Glob",
        "Grep",
        "WebFetch",
        "WebSearch",
        "Task",
        "TodoWrite"
      ],
      "deny" => []
    },
    "trustedDirectories" => [
      RUNSPACE_DIR
    ],
    "trustedRepositories" => [
      GITHUB_REPO,
      "#{GITHUB_REPO}/*"
    ]
  }.freeze

  def initialize
    @options = {
      max_iterations: 100,
      prompt: nil,
      working_dir: RUNSPACE_DIR,
      completion_marker: "RALPH_DONE"
    }
  end

  def run(args)
    command = args.shift

    case command
    when "start"
      parse_start_options(args)
      start
    when "stop"
      stop
    when "status"
      status
    when "config"
      show_config
    when "setup"
      setup_claude_permissions
    when "help", nil, "-h", "--help"
      show_help
    else
      puts "Unknown command: #{command}"
      show_help
      exit 1
    end
  end

  private

  def parse_start_options(args)
    OptionParser.new do |opts|
      opts.banner = "Usage: ralph_wiggum.rb start [options]"

      opts.on("-p", "--prompt PROMPT", "The task prompt for Claude") do |p|
        @options[:prompt] = p
      end

      opts.on("-f", "--file FILE", "Read prompt from file") do |f|
        @options[:prompt] = File.read(f)
      end

      opts.on("-d", "--dir DIR", "Working directory (default: ~/Documents/RunSpace)") do |d|
        @options[:working_dir] = File.expand_path(d)
      end

      opts.on("-m", "--max-iterations N", Integer, "Max iterations (default: 100)") do |n|
        @options[:max_iterations] = n
      end

      opts.on("-c", "--completion MARKER", "Completion marker (default: RALPH_DONE)") do |c|
        @options[:completion_marker] = c
      end
    end.parse!(args)
  end

  def start
    if running?
      puts "Ralph Wiggum is already running (PID: #{current_pid})"
      puts "Use 'ralph_wiggum.rb status' to check progress"
      puts "Use 'ralph_wiggum.rb stop' to stop"
      exit 1
    end

    unless @options[:prompt]
      puts "Error: No prompt provided. Use -p or -f option."
      exit 1
    end

    setup_claude_permissions
    save_config

    puts "(chuckles) I'm in danger..."
    puts "Starting Ralph Wiggum mode"
    puts "Working directory: #{@options[:working_dir]}"
    puts "Max iterations: #{@options[:max_iterations]}"
    puts "Completion marker: #{@options[:completion_marker]}"
    puts "Log file: #{LOG_FILE}"
    puts ""

    # Fork the process to run in background
    pid = fork do
      # Detach from terminal
      Process.setsid

      # Redirect output
      $stdout.reopen(LOG_FILE, "a")
      $stderr.reopen($stdout)
      $stdout.sync = true

      run_loop
    end

    # Detach the child process
    Process.detach(pid)
    File.write(PID_FILE, pid.to_s)

    puts "Ralph Wiggum started with PID: #{pid}"
    puts "Monitor with: tail -f #{LOG_FILE}"
    puts "Stop with: ralph_wiggum.rb stop"
  end

  def run_loop
    log "=" * 60
    log "Ralph Wiggum starting at #{Time.now}"
    log "Prompt: #{@options[:prompt][0..200]}..."
    log "=" * 60

    iteration = 0

    while iteration < @options[:max_iterations]
      iteration += 1
      log "\n>>> Iteration #{iteration}/#{@options[:max_iterations]} at #{Time.now}"

      # Build the Claude command
      claude_prompt = build_prompt(iteration)

      # Run Claude Code
      result = run_claude(claude_prompt)

      # Check for completion
      if result.include?(@options[:completion_marker])
        log "\n>>> COMPLETION MARKER FOUND!"
        log ">>> Ralph Wiggum completed successfully after #{iteration} iterations"
        cleanup
        exit 0
      end

      # Check for obvious success indicators
      if result.match?(/all tests pass|build succeeded|task completed/i)
        log "\n>>> Success indicators detected"
        log ">>> Continuing to verify..."
      end

      log ">>> Iteration #{iteration} complete, continuing..."
      sleep 2 # Brief pause between iterations
    end

    log "\n>>> MAX ITERATIONS REACHED (#{@options[:max_iterations]})"
    log ">>> Ralph Wiggum stopping - task may be incomplete"
    cleanup
  end

  def build_prompt(iteration)
    base_prompt = @options[:prompt]

    continuation = if iteration == 1
      <<~PROMPT
        #{base_prompt}

        IMPORTANT: You are running in Ralph Wiggum mode (autonomous loop).
        - Work autonomously without asking questions
        - If you encounter errors, fix them and continue
        - When the task is FULLY complete, output: #{@options[:completion_marker]}
        - Do NOT output the completion marker until everything is done and verified
        - You have full filesystem access to #{RUNSPACE_DIR}
        - You have access to repo #{GITHUB_REPO}
      PROMPT
    else
      <<~PROMPT
        Continue working on the task. This is iteration #{iteration}.

        Review your previous work and:
        1. Check for any errors or incomplete items
        2. Fix any issues found
        3. Continue with remaining work
        4. When FULLY complete and verified, output: #{@options[:completion_marker]}

        Original task: #{base_prompt[0..500]}
      PROMPT
    end

    continuation
  end

  def run_claude(prompt)
    Dir.chdir(@options[:working_dir]) do
      # Create a temp file for the prompt to handle special characters
      prompt_file = "/tmp/ralph_prompt_#{Process.pid}.txt"
      File.write(prompt_file, prompt)

      cmd = [
        "claude",
        "--print",
        "--dangerously-skip-permissions",
        "-p", prompt
      ].join(" ")

      log "Running: claude --print --dangerously-skip-permissions -p <prompt>"

      output = `#{cmd} 2>&1`
      log output

      File.delete(prompt_file) if File.exist?(prompt_file)
      output
    end
  rescue => e
    log "Error running Claude: #{e.message}"
    ""
  end

  def stop
    unless running?
      puts "Ralph Wiggum is not running"
      cleanup
      return
    end

    pid = current_pid
    puts "Stopping Ralph Wiggum (PID: #{pid})..."

    begin
      Process.kill("TERM", pid)
      sleep 1

      if process_running?(pid)
        Process.kill("KILL", pid)
      end

      puts "Ralph Wiggum stopped"
    rescue Errno::ESRCH
      puts "Process already stopped"
    end

    cleanup
  end

  def status
    if running?
      pid = current_pid
      config = load_config

      puts "Ralph Wiggum Status: RUNNING"
      puts "PID: #{pid}"
      puts "Working directory: #{config['working_dir']}"
      puts "Max iterations: #{config['max_iterations']}"
      puts "Started: #{config['started_at']}"
      puts ""
      puts "Recent log output:"
      puts "-" * 40
      system("tail -20 #{LOG_FILE}") if File.exist?(LOG_FILE)
    else
      puts "Ralph Wiggum Status: STOPPED"

      if File.exist?(LOG_FILE)
        puts ""
        puts "Last log entries:"
        puts "-" * 40
        system("tail -10 #{LOG_FILE}")
      end
    end
  end

  def show_config
    puts "Ralph Wiggum Configuration"
    puts "=" * 40
    puts "RunSpace Directory: #{RUNSPACE_DIR}"
    puts "GitHub Repository: #{GITHUB_REPO}"
    puts "PID File: #{PID_FILE}"
    puts "Log File: #{LOG_FILE}"
    puts ""
    puts "Claude Permissions:"
    puts JSON.pretty_generate(CLAUDE_SETTINGS)
  end

  def setup_claude_permissions
    # Create .claude directory if needed
    claude_dir = File.join(RUNSPACE_DIR, ".claude")
    FileUtils.mkdir_p(claude_dir)

    # Write settings file
    settings_file = File.join(claude_dir, "settings.json")

    existing = if File.exist?(settings_file)
      JSON.parse(File.read(settings_file)) rescue {}
    else
      {}
    end

    merged = deep_merge(existing, CLAUDE_SETTINGS)
    File.write(settings_file, JSON.pretty_generate(merged))

    puts "Claude permissions configured at #{settings_file}"
  end

  def show_help
    puts <<~HELP
      Ralph Wiggum Mode - Autonomous Claude Code Runner
      "(chuckles) I'm in danger"

      Usage: ralph_wiggum.rb <command> [options]

      Commands:
        start     Start Ralph Wiggum with a task
        stop      Stop the running instance
        status    Check current status and recent output
        config    Show configuration
        setup     Setup Claude permissions only
        help      Show this help

      Start Options:
        -p, --prompt PROMPT      The task prompt for Claude
        -f, --file FILE          Read prompt from file
        -d, --dir DIR            Working directory (default: ~/Documents/RunSpace)
        -m, --max-iterations N   Max iterations (default: 100)
        -c, --completion MARKER  Completion marker (default: RALPH_DONE)

      Examples:
        ralph_wiggum.rb start -p "Implement user authentication"
        ralph_wiggum.rb start -f task.md -m 50
        ralph_wiggum.rb status
        ralph_wiggum.rb stop

      Environment:
        RunSpace: #{RUNSPACE_DIR}
        GitHub:   #{GITHUB_REPO}
    HELP
  end

  def running?
    return false unless File.exist?(PID_FILE)
    process_running?(current_pid)
  end

  def current_pid
    File.read(PID_FILE).to_i
  end

  def process_running?(pid)
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH, Errno::EPERM
    false
  end

  def cleanup
    File.delete(PID_FILE) if File.exist?(PID_FILE)
  end

  def save_config
    config = {
      "prompt" => @options[:prompt],
      "working_dir" => @options[:working_dir],
      "max_iterations" => @options[:max_iterations],
      "completion_marker" => @options[:completion_marker],
      "started_at" => Time.now.to_s
    }
    File.write(CONFIG_FILE, JSON.pretty_generate(config))
  end

  def load_config
    return {} unless File.exist?(CONFIG_FILE)
    JSON.parse(File.read(CONFIG_FILE))
  rescue
    {}
  end

  def log(message)
    puts "[#{Time.now.strftime('%Y-%m-%d %H:%M:%S')}] #{message}"
  end

  def deep_merge(hash1, hash2)
    hash1.merge(hash2) do |_key, old_val, new_val|
      if old_val.is_a?(Hash) && new_val.is_a?(Hash)
        deep_merge(old_val, new_val)
      elsif old_val.is_a?(Array) && new_val.is_a?(Array)
        (old_val + new_val).uniq
      else
        new_val
      end
    end
  end
end

# Run if executed directly
if __FILE__ == $PROGRAM_NAME
  RalphWiggum.new.run(ARGV)
end
