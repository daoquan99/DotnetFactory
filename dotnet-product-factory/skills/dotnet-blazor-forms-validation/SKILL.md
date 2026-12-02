---
name: dotnet-blazor-forms-validation
description: >-
  Build forms, validate data, and handle user input across all Blazor render modes (Static SSR,
  Interactive Server, WebAssembly, Auto). Covers EditForm, FormName + SupplyParameterFromForm,
  EditContext, built-in input components, DataAnnotations/FluentValidation, InputFile, and Antiforgery.
license: MIT
---

# Blazor Forms, User Input & Validation

> Adapted from [dotnet/skills](https://github.com/dotnet/skills) (`dotnet-blazor/collect-user-input`, MIT).

Read [rules/AGENTS.md](../../rules/AGENTS.md) and [dotnet-blazor](../dotnet-blazor/SKILL.md).

## 1. Match the Form Pattern to Render Mode

| Render Mode | Form Mechanism |
| :--- | :--- |
| **Static SSR (None)** | `EditForm` with `FormName`, `[SupplyParameterFromForm]`, `Enhance`, `<AntiforgeryToken />` (automatic in `EditForm`). No `@bind` events or live `@onchange`. |
| **Interactive Server** | `EditForm` with `@bind-Value`, real-time validation, dynamic field updates. |
| **Interactive WASM / Auto** | Same as Server, but async server-side uniqueness checks must call HTTP APIs. |

## 2. Dual-Compatible `EditForm` Pattern (Works in Both SSR & Interactive)

```razor
<EditForm Model="Model" OnValidSubmit="HandleSubmitAsync" FormName="create-order" Enhance>
    <DataAnnotationsValidator />
    <ValidationSummary />

    <label for="order-code">Code</label>
    <InputText id="order-code" @bind-Value="Model!.Code" />
    <ValidationMessage For="() => Model!.Code" />

    <button type="submit" disabled="@_isSubmitting">Save order</button>
</EditForm>

@code {
    [SupplyParameterFromForm]
    private CreateOrderModel? Model { get; set; }

    private bool _isSubmitting;

    protected override void OnInitialized() => Model ??= new();
}
```

- Provide **either** `Model` **or** `EditContext` on `EditForm` — never both.
- Never combine `OnSubmit` with `OnValidSubmit` / `OnInvalidSubmit`.
- Always bind to a dedicated ViewModel/InputModel — never bind `EditForm` directly to an EF Core tracked Entity.

## 3. Advanced Validation & Built-In Inputs

- Use `EditContext` + `ValidationMessageStore` to map backend RFC 7807 `ProblemDetails` field errors (`400`/`409`) back onto individual fields without losing user input (`_messageStore.Add(() => Model.Code, err); _editContext.NotifyValidationStateChanged();`).
- Built-in inputs (`InputText`, `InputTextArea`, `InputNumber<T>`, `InputDate<T>`, `InputCheckbox`, `InputSelect<T>`, `InputRadioGroup<T>`, `InputFile`): always pair with `<label for="...">` for WCAG accessibility.
- **`InputFile` (interactive only)**: Always enforce strict max file size (`OpenReadStream(maxAllowedSize)`), validate allowed content types/magic bytes server-side, and stream rather than buffering huge uploads in memory.

## Verification

- Test form validation messages, valid submit, server-returned `ValidationMessageStore` errors, and double-submit guard via **bUnit** (and Playwright E2E for SSR `Enhance` / `InputFile` flows).
