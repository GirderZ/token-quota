using System;
using System.Diagnostics;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using Json = System.Collections.Generic.Dictionary<string, object>;

namespace TokenQuota;

// 同一时间只发一个请求。只保留对应的响应，忽略通知，不记录协议内容。
internal sealed class QuotaClient : IDisposable
{
    private readonly JavaScriptSerializer json = new() { MaxJsonLength = 8_000_000 };
    private readonly object gate = new();
    private Process server;
    private int sequence;
    private bool disposed;

    public async Task<Snapshot> Fetch()
    {
        try
        {
            if (server == null || server.HasExited)
            {
                Stop();
                var info = CodexCli.Command();
                lock (gate)
                {
                    if (disposed) throw new ObjectDisposedException(nameof(QuotaClient));
                    server = Process.Start(info);
                    server.BeginErrorReadLine();
                }
                await Request("initialize", new { clientInfo = new {
                    name = "token_quota_windows", title = "TokenQuota", version = Program.Version
                } });
                await Send(new { method = "initialized", @params = new { } });
            }
            var data = new Snapshot(await Request("account/rateLimits/read", new { }), DateTime.Now);
            if (string.IsNullOrWhiteSpace(data.Plan))
            {
                try
                {
                    var result = await Request("account/read", new { refreshToken = false });
                    data.Plan = (result.Get("account") as Json).Get("planType") as string;
                }
                catch (QuotaError) { Stop(); } // 套餐查不到时仍显示有效额度。
            }
            return data;
        }
        catch (QuotaError) { Stop(); throw; }
        catch (Exception)
        {
            Stop();
            throw new QuotaError("无法连接 Codex CLI，请检查安装和登录状态");
        }
    }

    private Task Send(object message) => server.StandardInput.WriteLineAsync(json.Serialize(message));

    private async Task<Json> Request(string method, object args)
    {
        int id = ++sequence;
        await Send(new { id, method, @params = args });
        var timeout = Task.Delay(TimeSpan.FromSeconds(25));
        while (true)
        {
            var read = server.StandardOutput.ReadLineAsync();
            if (await Task.WhenAny(read, timeout) == timeout)
                throw new QuotaError("额度读取超时，请检查网络后刷新");
            var line = await read;
            if (line == null) throw new QuotaError("Codex 连接已断开，稍后自动重连");
            if (json.DeserializeObject(line) is not Json reply || !Equals(reply.Get("id"), id)) continue;
            if (reply.Get("error") != null) throw new QuotaError("读取失败，请检查 Codex 登录状态和网络");
            return reply.Get("result") as Json ?? throw new QuotaError("Codex 返回的数据为空");
        }
    }

    private void Stop()
    {
        lock (gate)
        {
            using var child = server;
            server = null;
            if (child == null || child.HasExited) return;
            try
            {
                child.StandardInput.Close();
                if (!child.WaitForExit(800)) child.Kill();
            }
            catch (InvalidOperationException) { } // 进程已退出。
            catch (System.IO.IOException) { } // 管道已关闭。
        }
    }

    public void Dispose()
    {
        lock (gate) disposed = true;
        Stop();
    }
}
