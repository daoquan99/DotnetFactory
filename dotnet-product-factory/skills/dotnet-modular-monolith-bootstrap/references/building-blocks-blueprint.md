# BuildingBlocks & Build Props Blueprint (`<Project>`)

Tài liệu tham khảo cấu trúc cốt lõi khi khởi tạo solution mới. Thay `<Project>` bằng tiền tố solution của bạn (ví dụ `Acme`).

## 1. `Directory.Build.props` & `Directory.Packages.props`

```xml
<!-- Directory.Build.props -->
<Project>
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework> <!-- hoặc net11.0 theo global.json -->
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
    <GenerateDocumentationFile>true</GenerateDocumentationFile>
    <NoWarn>$(NoWarn);1591</NoWarn>
    <Deterministic>true</Deterministic>
  </PropertyGroup>
</Project>
```

```xml
<!-- Directory.Packages.props -->
<Project>
  <PropertyGroup>
    <ManagePackageVersionsCentrally>true</ManagePackageVersionsCentrally>
    <CentralPackageTransitivePinningEnabled>true</CentralPackageTransitivePinningEnabled>
  </PropertyGroup>
  <ItemGroup>
    <!-- Lưu ý license OSS/MIT: MediatR >= 13 và FluentAssertions >= 8 chuyển sang license thương mại.
         Pin bản OSS miễn phí (vd. MediatR 12.x) hoặc dùng phương án MIT (AwesomeAssertions / Shouldly / mediator nội bộ). -->
    <PackageVersion Include="MediatR" Version="12.4.1" />
    <PackageVersion Include="FluentValidation" Version="..." />
    <PackageVersion Include="FluentValidation.DependencyInjectionExtensions" Version="..." />
    <PackageVersion Include="Microsoft.EntityFrameworkCore" Version="..." />
    <PackageVersion Include="Microsoft.EntityFrameworkCore.SqlServer" Version="..." />
    <PackageVersion Include="Microsoft.EntityFrameworkCore.Design" Version="..." />
    <PackageVersion Include="Dapper" Version="..." />
    <PackageVersion Include="RabbitMQ.Client" Version="..." />
    <PackageVersion Include="xunit" Version="..." />
    <PackageVersion Include="AwesomeAssertions" Version="..." /> <!-- hoặc FluentAssertions 7.x / Shouldly -->
    <PackageVersion Include="NSubstitute" Version="..." />
    <PackageVersion Include="NetArchTest.Rules" Version="..." />
    <PackageVersion Include="Testcontainers.MsSql" Version="..." />
    <PackageVersion Include="Testcontainers.RabbitMq" Version="..." />
  </ItemGroup>
</Project>
```

## 2. `Entity` & `AggregateRoot` (`<Project>.BuildingBlocks.Domain.Abstractions`)

```csharp
public abstract class Entity : IAuditable, IEquatable<Entity>
{
    public Guid Id { get; protected init; } = Guid.CreateVersion7();
    public DateTimeOffset CreatedAtUtc { get; private set; } = DateTimeOffset.UtcNow;
    public Guid? CreatedBy { get; private set; }
    public DateTimeOffset? UpdatedAtUtc { get; private set; }
    public Guid? UpdatedBy { get; private set; }

    protected Entity() { }
    protected Entity(Guid id) => Id = id == Guid.Empty ? Guid.CreateVersion7() : id;

    public void SetCreatedAudit(DateTimeOffset createdAtUtc, Guid? createdBy)
        => (CreatedAtUtc, CreatedBy) = (createdAtUtc, createdBy);

    public void SetUpdatedAudit(DateTimeOffset updatedAtUtc, Guid? updatedBy)
        => (UpdatedAtUtc, UpdatedBy) = (updatedAtUtc, updatedBy);

    protected static void CheckRule(IBusinessRule rule)
    {
        if (rule.IsBroken()) throw new DomainException(rule.Error);
    }

    public bool Equals(Entity? other) => other is not null && other.GetType() == GetType() && other.Id == Id;
    public override bool Equals(object? obj) => obj is Entity entity && Equals(entity);
    public override int GetHashCode() => HashCode.Combine(GetType(), Id);
}

public abstract class AggregateRoot : Entity, IAggregateRoot, ISoftDeleted
{
    private readonly List<IDomainEvent> _domainEvents = [];
    public IReadOnlyCollection<IDomainEvent> DomainEvents => _domainEvents.AsReadOnly();
    public bool IsDeleted { get; private set; }
    public DateTimeOffset? DeletedAtUtc { get; private set; }
    public Guid? DeletedBy { get; private set; }
    public byte[] RowVersion { get; private set; } = [];

    protected AggregateRoot() { }
    protected AggregateRoot(Guid id) : base(id) { }

    protected void RaiseDomainEvent(IDomainEvent domainEvent) => _domainEvents.Add(domainEvent);
    public void ClearDomainEvents() => _domainEvents.Clear();

    public virtual void SoftDelete(DateTimeOffset deletedAtUtc, Guid? deletedBy)
    {
        if (IsDeleted) return;
        IsDeleted = true;
        DeletedAtUtc = deletedAtUtc;
        DeletedBy = deletedBy;
    }

    public virtual void Restore() => (IsDeleted, DeletedAtUtc, DeletedBy) = (false, null, null);
}
```

## 3. CQRS Contracts & MediatR Pipeline (`<Project>.BuildingBlocks.Application.Abstractions.CQRS`)

```csharp
public interface IBaseCommand { }
public interface ICommand : IRequest<Result>, IBaseCommand { }
public interface ICommand<TResponse> : IRequest<Result<TResponse>>, IBaseCommand { }
public interface ICommandHandler<in TCommand> : IRequestHandler<TCommand, Result> where TCommand : ICommand { }
public interface ICommandHandler<in TCommand, TResponse> : IRequestHandler<TCommand, Result<TResponse>> where TCommand : ICommand<TResponse> { }

public interface IQuery<TResponse> : IRequest<Result<TResponse>> { }
public interface IQueryHandler<in TQuery, TResponse> : IRequestHandler<TQuery, Result<TResponse>> where TQuery : IQuery<TResponse> { }
```

Thứ tự đăng ký MediatR Behaviors ở Host:
1. `ExceptionHandlingBehavior` (chuyển `DomainException` → `Result.Failure`)
2. `LoggingBehavior`
3. `ValidationBehavior` (FluentValidation)
4. `PerformanceBehavior` (cảnh báo khi vượt ngưỡng ms)

## 4. `ModuleDbContextBase` (`<Project>.BuildingBlocks.Infrastructure.Persistence`)

Nguyên tắc bắt buộc trong `SaveChangesAsync`:
1. `ApplyAuditInformation()` qua `IClock.UtcNow` & `ICurrentActor.UserId`.
2. Thu thập và xóa `DomainEvents` khỏi tracked aggregates.
3. Gọi `IDomainEventOutboxDispatcher.DispatchAsync(...)` để các translator enqueue `OutboxMessage` vào cùng `DbContext`.
4. Gọi `base.SaveChangesAsync(ct)` để **Aggregate + OutboxMessages** cùng commit/rollback trong một transaction. Nếu lỗi, detach các `OutboxMessage` mới thêm để không lưu nhầm ở lần retry sau.
5. Mỗi module khai báo `I<Module>UnitOfWork : IUnitOfWork` riêng và đăng ký `AddScoped<I<Module>UnitOfWork>(sp => sp.GetRequiredService<<Module>DbContext>())` để tránh đè DI `IUnitOfWork` giữa các module. Trong `SaveChangesAsync`, map `DbUpdateConcurrencyException` → `OptimisticConcurrencyException` và lỗi unique SQL (`2601`/`2627`) → `UniqueConstraintViolationException`.

## 5. `ResultHttpExtensions` (`<Project>.BuildingBlocks.Presentation.Errors`)

Ánh xạ `ErrorType` → HTTP status qua `Results.Problem(..., extensions: { errorCode, errorType })`:
- `Validation` → `400`, `Unauthorized` → `401`, `Forbidden` → `403`, `NotFound` → `404`, `Conflict` → `409`, `RateLimited` → `429`, `Unavailable` → `503`, mặc định → `500`.
