
# .NET Clean Architecture Project Generator 🚀

This repository contains a Bash script that scaffolds a new .NET solution following Clean Architecture principles. The script creates a solution with Domain, Application, Infrastructure and API projects, sets up EF Core, and optionally wires up patterns and tools such as Unit of Work, Serilog and Docker.

## Prerequisites

- Bash (standard on Linux/macOS)
- .NET SDK 6.0 or later installed and available on PATH (the script detects the installed SDK version and adjusts EF Core package choices accordingly)

## Features

- Creates a Clean Architecture solution with these projects: Domain, Application, Infrastructure, API
- Scaffolds a sample entity and a simple controller
- Adds EF Core packages appropriate for your SDK version (6, 7, or 8)
- Optional: Unit of Work pattern (IUnitOfWork + basic implementation)
- Optional: Serilog integration (console logging + sample configuration)
- Optional: Docker multi-stage Dockerfile for the API and a docker-compose.yml

## Usage

1. Make the script executable (the script in this repo is named `create-clean-architecture.sh`):

```bash
chmod +x create-clean-architecture.sh
```

2. Run the script:

```bash
./create-clean-architecture.sh
```

3. Follow the interactive prompts. Example prompts you'll see:

- Enter your .NET project name (e.g., MyProject, Company.Product.API): YourSolutionName
- Add Unit of Work pattern? (y/n): y
- Add Serilog logging? (y/n): y
- Add Dockerfile + docker-compose? (y/n): n

When finished the script prints a DONE message and the new solution directory will be created.

## Resulting Solution Structure (example)
```
YourSolutionName/
├── src/
│   ├── YourSolutionName.sln
│   ├── YourSolutionName.API/
│   │   ├── Configurations/    # DB setup and config
│   │   ├── Controllers/       # sample controllers
│   │   ├── Program.cs         # DI and app startup
│   │   └── Dockerfile         # (If you enabled Docker)
│   ├── YourSolutionName.Application/ # Interfaces, DTOs, handler
│   ├── YourSolutionName.Domain/      # Entities and value objects
│   │   └── Entities/
│   └── YourSolutionName.Infrastructure/ # Persistence and external services
│       └── Persistence/       # AppDbContext, UnitOfWork (if enabled)
└── docker-compose.yml         # (Optional, created when Docker support is enabled)
```

## Notes & Tips

- The script attempts to detect your installed .NET SDK version. If you have multiple SDKs installed, `dotnet --list-sdks` shows them; the script will use the system default.
- The generated projects are a starting point — review and adapt namespaces, DI registrations, EF migrations, and any security settings for your needs.

## Contributing

If you'd like to improve the script or README, open a pull request. Small improvements such as bug fixes, better prompts, tests or more configuration options are welcome.

## License

This repository is provided as-is. Feel free to reuse and adapt the script for your own projects.

