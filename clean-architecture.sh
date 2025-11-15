#!/bin/bash


set -e

while true; do
    read -p "Enter your .NET project name (e.g., MyProject, Company.Product.API): " SOLUTION_NAME

    if [[ "$SOLUTION_NAME" =~ ^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)*$ ]]; then
        break
    else
        echo "❌ Invalid project name."
        echo "Must match .NET naming rules."
        echo "Examples: MyProject, Company.Product.API"
    fi
done

echo "Creating Clean Architecture solution: $SOLUTION_NAME"

read -p "Add Unit of Work pattern? (y/n): " ENABLE_UOW
read -p "Add Serilog logging? (y/n): " ENABLE_SERILOG
read -p "Add Dockerfile + docker-compose? (y/n): " ENABLE_DOCKER

mkdir -p "$SOLUTION_NAME"
cd "$SOLUTION_NAME"

mkdir -p src tests
cd src

dotnet new sln -n "$SOLUTION_NAME"

# ----------------------------------
# Projects
# ----------------------------------
dotnet new classlib -n "$SOLUTION_NAME.Domain"
dotnet new classlib -n "$SOLUTION_NAME.Application"
dotnet new classlib -n "$SOLUTION_NAME.Infrastructure"
dotnet new webapi   -n "$SOLUTION_NAME.API"

dotnet sln add $SOLUTION_NAME.*/*.csproj

# References
dotnet add "$SOLUTION_NAME.Application/$SOLUTION_NAME.Application.csproj" reference "$SOLUTION_NAME.Domain/$SOLUTION_NAME.Domain.csproj"
dotnet add "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj" reference "$SOLUTION_NAME.Application/$SOLUTION_NAME.Application.csproj" "$SOLUTION_NAME.Domain/$SOLUTION_NAME.Domain.csproj"
dotnet add "$SOLUTION_NAME.API/$SOLUTION_NAME.API.csproj" reference "$SOLUTION_NAME.Application/$SOLUTION_NAME.Application.csproj" "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj"


# ------------------------------------------
# Detect .NET SDK version
# ------------------------------------------
echo "Checking installed .NET SDK version..."

DOTNET_VERSION=$(dotnet --version 2>/dev/null)

if [[ $? -ne 0 ]]; then
    echo "❌ ERROR: .NET SDK not found. Please install .NET before running this script."
    exit 1
fi

echo "➡ Detected .NET SDK version: $DOTNET_VERSION"

# Extract major version (8, 7, 6…)
DOTNET_MAJOR=$(echo "$DOTNET_VERSION" | cut -d'.' -f1)

echo "➡ Using .NET major version: $DOTNET_MAJOR"

# Validate supported versions
if [[ "$DOTNET_MAJOR" -lt 6 ]]; then
    echo "❌ ERROR: Your .NET SDK version is too old. Minimum supported version is .NET 6."
    exit 1
fi

echo "✔ .NET version is supported."
echo
echo "----------------------------------------"
echo "Installing EF Core packages for .NET $DOTNET_MAJOR"
echo "----------------------------------------"

# ------------------------------------------
# Install EF Core packages depending on .NET version
# ------------------------------------------

if [[ "$DOTNET_MAJOR" -ge 8 ]]; then
    # EF Core 8
    EFCORE_VERSION="8"
    echo "✔ Using EF Core >= 8 packages (recommended for .NET 8+)"
elif [[ "$DOTNET_MAJOR" -eq 7 ]]; then
    # EF Core 7
    EFCORE_VERSION="7"
    echo "✔ Using EF Core 7 packages for .NET 7"
elif [[ "$DOTNET_MAJOR" -eq 6 ]]; then
    # EF Core 6
    EFCORE_VERSION="6"
    echo "✔ Using EF Core 6 packages for .NET 6"
fi

echo "➡ Installing EF Core $EFCORE_VERSION.x packages…"

dotnet add "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj" package Microsoft.EntityFrameworkCore -v "$EFCORE_VERSION.*"
dotnet add "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj" package Microsoft.EntityFrameworkCore.Design -v "$EFCORE_VERSION.*"
dotnet add "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj" package Microsoft.EntityFrameworkCore.Sqlite -v "$EFCORE_VERSION.*"
dotnet add "$SOLUTION_NAME.Infrastructure/$SOLUTION_NAME.Infrastructure.csproj" package Microsoft.EntityFrameworkCore.Tools -v "$EFCORE_VERSION.*"

dotnet add "$SOLUTION_NAME.API/$SOLUTION_NAME.API.csproj" package Microsoft.EntityFrameworkCore.Design -v "$EFCORE_VERSION.*"

echo "✔ EF Core $EFCORE_VERSION.x packages installed"
echo

# ----------------------------------
# Basic Structure
# ----------------------------------
mkdir -p "$SOLUTION_NAME.Domain/Entities"
mkdir -p "$SOLUTION_NAME.Infrastructure/Persistence"
mkdir -p "$SOLUTION_NAME.API/Configurations"

# Domain entity
cat <<EOF > "$SOLUTION_NAME.Domain/Entities/WeatherRecord.cs"
namespace $SOLUTION_NAME.Domain.Entities;

public class WeatherRecord
{
    public int Id { get; set; }
    public string Summary { get; set; } = string.Empty;
    public int TemperatureC { get; set; }
}
EOF

# DbContext
cat <<EOF > "$SOLUTION_NAME.Infrastructure/Persistence/AppDbContext.cs"
using Microsoft.EntityFrameworkCore;
using $SOLUTION_NAME.Domain.Entities;

namespace $SOLUTION_NAME.Infrastructure.Persistence;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options) {}

    public DbSet<WeatherRecord> WeatherRecords => Set<WeatherRecord>();
}
EOF

# ----------------------------------
# Optional Unit of Work
# ----------------------------------
if [[ "$ENABLE_UOW" == "y" ]]; then
    echo "Adding Unit of Work..."

    mkdir -p "$SOLUTION_NAME.Application/Interfaces"

    # IUnitOfWork
    cat <<EOF > "$SOLUTION_NAME.Application/Interfaces/IUnitOfWork.cs"
namespace $SOLUTION_NAME.Application.Interfaces;

public interface IUnitOfWork
{
    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
EOF

    # Implementation
    cat <<EOF > "$SOLUTION_NAME.Infrastructure/Persistence/UnitOfWork.cs"
using $SOLUTION_NAME.Application.Interfaces;

namespace $SOLUTION_NAME.Infrastructure.Persistence;

public class UnitOfWork : IUnitOfWork
{
    private readonly AppDbContext _db;

    public UnitOfWork(AppDbContext db)
    {
        _db = db;
    }

    public Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
        => _db.SaveChangesAsync(cancellationToken);
}
EOF

fi

# ----------------------------------
# Optional Serilog Configuration
# ----------------------------------
if [[ "$ENABLE_SERILOG" == "y" ]]; then
    echo "Adding Serilog..."

    dotnet add "$SOLUTION_NAME.API/$SOLUTION_NAME.API.csproj" package Serilog.AspNetCore
    dotnet add "$SOLUTION_NAME.API/$SOLUTION_NAME.API.csproj" package Serilog.Sinks.Console

    # Modify Program.cs
    PROGRAM_FILE="$SOLUTION_NAME.API/Program.cs"

    sed -i '1s/^/using Serilog;\n/' "$PROGRAM_FILE"
    sed -i '/var builder = WebApplication.CreateBuilder(args);/a \
builder.Host.UseSerilog((ctx, lc) => lc\n    .ReadFrom.Configuration(ctx.Configuration)\n    .WriteTo.Console());' "$PROGRAM_FILE"

cat <<EOF > "$SOLUTION_NAME.API/appsettings.Development.json"
{
  "Serilog": {
    "MinimumLevel": "Information",
    "WriteTo": [
      { "Name": "Console" }
    ]
  },
  "ConnectionStrings": {
    "DefaultConnection": "Data Source=app.db"
  }
}
EOF

else
cat <<EOF > "$SOLUTION_NAME.API/appsettings.Development.json"
{
  "ConnectionStrings": {
    "DefaultConnection": "Data Source=app.db"
  }
}
EOF
fi

# ----------------------------------
# API: Add database setup
# ----------------------------------
cat <<EOF > "$SOLUTION_NAME.API/Configurations/DatabaseSetup.cs"
using Microsoft.EntityFrameworkCore;
using $SOLUTION_NAME.Infrastructure.Persistence;

namespace $SOLUTION_NAME.API.Configurations;

public static class DatabaseSetup
{
    public static IServiceCollection AddDatabase(this IServiceCollection services, IConfiguration config)
    {
        services.AddDbContext<AppDbContext>(options =>
        {
            options.UseSqlite(config.GetConnectionString("DefaultConnection"));
        });

        return services;
    }
}
EOF

PROGRAM_FILE="$SOLUTION_NAME.API/Program.cs"
sed -i '/builder.Services.AddControllers()/a builder.Services.AddDatabase(builder.Configuration);' "$PROGRAM_FILE"

# ----------------------------------
# Controller
# ----------------------------------
mkdir -p "$SOLUTION_NAME.API/Controllers"
cat <<EOF > "$SOLUTION_NAME.API/Controllers/WeatherController.cs"
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using $SOLUTION_NAME.Infrastructure.Persistence;

namespace $SOLUTION_NAME.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class WeatherController : ControllerBase
{
    private readonly AppDbContext _db;

    public WeatherController(AppDbContext db)
    {
        _db = db;
    }

    [HttpGet]
    public async Task<IActionResult> Get() =>
        Ok(await _db.WeatherRecords.ToListAsync());
}
EOF

rm -f "$SOLUTION_NAME.API/WeatherForecast.cs" "$SOLUTION_NAME.API/Controllers/WeatherForecastController.cs"

# ----------------------------------
# Docker
# ----------------------------------
if [[ "$ENABLE_DOCKER" == "y" ]]; then
echo "Adding Dockerfile + docker-compose..."
sleep 0.5s
# Dockerfile
cat <<EOF > "$SOLUTION_NAME.API/Dockerfile"
FROM mcr.microsoft.com/dotnet/aspnet:8.0 AS base
WORKDIR /app

FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY . .
RUN dotnet publish -c Release -o /app

FROM base AS final
WORKDIR /app
COPY --from=build /app .
ENTRYPOINT ["dotnet", "$SOLUTION_NAME.API.dll"]
EOF


# docker-compose.yml
cat <<EOF > "../docker-compose.yml"
services:
  api:
    build: ./src/$SOLUTION_NAME.API
    ports:
      - "5000:8080"
    volumes:
      - ./src/$SOLUTION_NAME.API:/app
EOF

fi

echo "DONE! 🎉"
echo "Your Clean Architecture template is ready."

