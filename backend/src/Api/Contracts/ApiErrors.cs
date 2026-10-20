namespace MangaManagement.Contracts;

public static class ApiErrors
{
    public static Task Write(HttpContext context, int status, string code, string message)
    {
        context.Response.StatusCode = status;
        return context.Response.WriteAsJsonAsync(new
        {
            Error = new { Code = code, Message = message, RequestId = context.TraceIdentifier, Details = new { }, Retryable = status is 429 or 503 }
        }, context.RequestAborted);
    }
}
