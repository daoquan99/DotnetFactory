# Ví dụ Vertical Slice chuẩn (`<Project>.Modules.Billing`)

Minh họa một lát cắt hoàn chỉnh từ Domain → Application → Presentation → UnitTest cho thao tác **Tạo hóa đơn (`Invoices/Commands/CreateInvoice/`)** theo chế độ **`single-tenant`** (mặc định tối giản) kèm chú thích mở rộng cho **`user-scoped`** và **`multi-tenant`** (chỉ thêm `<TenantKey>` khi bài toán thực sự là Multi-Tenant).

## 1. Domain (`Billing.Domain/Invoices/Invoice.cs`)

```csharp
public sealed class Invoice : AggregateRoot
{
    public string Code { get; private set; } = string.Empty;
    public decimal Amount { get; private set; }
    // Nếu user-scoped: thêm `public Guid OwnerUserId { get; private set; }`
    // Nếu multi-tenant: thêm `public Guid <TenantKey> { get; private set; }` (vd. TenantId / WorkspaceId / OrganizationId)

    private Invoice() { } // EF Core

    public static Result<Invoice> Create(string code, decimal amount)
    {
        var normalizedCode = code?.Trim().ToUpperInvariant() ?? string.Empty;
        if (string.IsNullOrWhiteSpace(normalizedCode))
            return Result.Failure<Invoice>(Error.Validation("Billing.CodeRequired", "Mã hóa đơn bắt buộc."));
        if (amount <= 0)
            return Result.Failure<Invoice>(Error.Validation("Billing.InvalidAmount", "Số tiền phải > 0."));

        var invoice = new Invoice
        {
            Id = Guid.CreateVersion7(),
            Code = normalizedCode,
            Amount = amount
        };

        invoice.RaiseDomainEvent(new InvoiceCreatedDomainEvent(invoice.Id, invoice.Code));
        return Result.Success(invoice);
    }
}
```

## 2. Application (`Billing.Application/Invoices/Commands/CreateInvoice/`)

```csharp
// Single-tenant: triển khai IAuthorizedRequest (RBAC permission).
// Nếu multi-tenant: thay bằng ITenantScopedRequest (gồm <TenantKey> + RequiredPermission).
public sealed record CreateInvoiceCommand(string Code, decimal Amount)
    : ICommand<Guid>, IAuthorizedRequest
{
    public string RequiredPermission => "billing.invoices.write";
}

public sealed class CreateInvoiceCommandValidator : AbstractValidator<CreateInvoiceCommand>
{
    public CreateInvoiceCommandValidator()
    {
        RuleFor(x => x.Code).NotEmpty().MaximumLength(64);
        RuleFor(x => x.Amount).GreaterThan(0);
    }
}

public sealed class CreateInvoiceCommandHandler(
    IInvoiceRepository repository,
    IBillingUnitOfWork unitOfWork) // UnitOfWork riêng của module Billing (tránh đè DI giữa các module)
    : ICommandHandler<CreateInvoiceCommand, Guid>
{
    public async Task<Result<Guid>> Handle(CreateInvoiceCommand request, CancellationToken ct)
    {
        var normalizedCode = request.Code.Trim().ToUpperInvariant();
        if (await repository.ExistsByCodeAsync(normalizedCode, ct))
            return Result.Failure<Guid>(Error.Conflict("Billing.DuplicateCode", "Mã hóa đơn đã tồn tại."));

        var created = Invoice.Create(normalizedCode, request.Amount);
        if (created.IsFailure)
            return Result.Failure<Guid>(created.Error);

        await repository.AddAsync(created.Value, ct);
        try
        {
            await unitOfWork.SaveChangesAsync(ct);
        }
        catch (UniqueConstraintViolationException)
        {
            return Result.Failure<Guid>(Error.Conflict("Billing.DuplicateCode", "Mã hóa đơn đã tồn tại."));
        }

        return Result.Success(created.Value.Id);
    }
}
```

## 3. Presentation (`Billing.Presentation/Endpoints/V1/Invoices/CreateInvoiceEndpoint.cs`)

```csharp
public sealed record CreateInvoiceRequest(string Code, decimal Amount);

public sealed class CreateInvoiceEndpoint : IEndpoint
{
    public void MapEndpoint(IEndpointRouteBuilder app)
    {
        // Single-tenant / User-scoped: /api/v1/invoices
        // Multi-tenant: /api/v1/<tenants>/{tenantId:guid}/invoices (xác minh membership từ principal)
        app.MapPost("/api/v1/invoices",
            async (CreateInvoiceRequest body, ISender sender, CancellationToken ct) =>
            {
                var result = await sender.Send(new CreateInvoiceCommand(body.Code, body.Amount), ct);
                return result.IsSuccess
                    ? Results.Created($"/api/v1/invoices/{result.Value}", new { id = result.Value })
                    : result.ToProblemDetails();
            })
            .RequireAuthorization();
    }
}
```

> Nhớ đăng ký `services.AddSingleton<IEndpoint, CreateInvoiceEndpoint>();` trong `Billing.Presentation/DependencyInjection.cs`.

## 4. Unit Test (`Billing.UnitTests/Application/Invoices/CreateInvoiceCommandHandlerTests.cs`)

```csharp
[Fact]
public async Task Handle_WhenDuplicateCode_ReturnsConflict_AndDoesNotSave()
{
    var repo = Substitute.For<IInvoiceRepository>();
    var uow = Substitute.For<IBillingUnitOfWork>();
    repo.ExistsByCodeAsync("INV-01", Arg.Any<CancellationToken>()).Returns(true);

    var handler = new CreateInvoiceCommandHandler(repo, uow);
    var result = await handler.Handle(new CreateInvoiceCommand(" inv-01 ", 100m), CancellationToken.None);

    result.IsFailure.Should().BeTrue();
    result.Error.Type.Should().Be(ErrorType.Conflict);
    await uow.DidNotReceive().SaveChangesAsync(Arg.Any<CancellationToken>());
}

[Fact]
public async Task Handle_WhenUniqueConstraintRaceOccurs_ReturnsConflict()
{
    var repo = Substitute.For<IInvoiceRepository>();
    var uow = Substitute.For<IBillingUnitOfWork>();
    repo.ExistsByCodeAsync("INV-02", Arg.Any<CancellationToken>()).Returns(false);
    uow.SaveChangesAsync(Arg.Any<CancellationToken>())
        .Returns<Task<int>>(_ => throw new UniqueConstraintViolationException("IX_Invoices_Code"));

    var handler = new CreateInvoiceCommandHandler(repo, uow);
    var result = await handler.Handle(new CreateInvoiceCommand("INV-02", 100m), CancellationToken.None);

    result.IsFailure.Should().BeTrue();
    result.Error.Type.Should().Be(ErrorType.Conflict);
}
```
