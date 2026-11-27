// Cooling-Off Vault demo frontend.
// Read path uses plain JSON-RPC providers (no wallet needed).
// Write path uses the visitor's injected wallet on Base Sepolia.
const C = window.VAULT_CONFIG;

const FEED_ABI = [
  "function price() view returns (uint256)",
  "function crash(uint256 dropBps)",
  "function setPrice(uint256 newPrice)"
];
const VAULT_ABI = [
  "function balances(address) view returns (uint256)",
  "function totalDeposits() view returns (uint256)",
  "function coolingOffUntil() view returns (uint256)",
  "function isLocked() view returns (bool)",
  "function lockCount() view returns (uint256)",
  "function deposit() payable",
  "function withdraw(uint256 amount)"
];

const $ = (id) => document.getElementById(id);
const log = (msg) => { $("log").textContent = msg + "\n" + $("log").textContent; };
const fmtEth = (wei) => Number(ethers.formatEther(wei)).toFixed(4) + " ETH";
const fmtPrice = (p) => "$" + (Number(p) / 1e8).toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });

let signer = null;
let account = null;

const readProvider = new ethers.JsonRpcProvider(C.baseSepoliaRpc);
const feed = C.feedAddress ? new ethers.Contract(C.feedAddress, FEED_ABI, readProvider) : null;
const vault = C.vaultAddress ? new ethers.Contract(C.vaultAddress, VAULT_ABI, readProvider) : null;

function renderContracts() {
  const link = (label, addr, explorer) =>
    addr ? `${label}: <a href="${explorer}/address/${addr}" target="_blank" rel="noreferrer">${addr}</a>`
         : `${label}: not deployed yet`;
  $("contracts").innerHTML = [
    link("Price feed (Base Sepolia)", C.feedAddress, C.baseExplorer),
    link("Vault (Base Sepolia)", C.vaultAddress, C.baseExplorer),
    link("Reactive locker (Lasna)", C.lockerAddress, C.lasnaExplorer)
  ].join("<br>");
}

async function refresh() {
  if (!feed || !vault) {
    $("lockState").textContent = "Contracts not deployed yet";
    $("price").textContent = "-";
    return;
  }
  try {
    const [price, locked, until, total, locks] = await Promise.all([
      feed.price(), vault.isLocked(), vault.coolingOffUntil(), vault.totalDeposits(), vault.lockCount()
    ]);
    $("price").textContent = fmtPrice(price);
    $("totalDeposits").textContent = fmtEth(total);
    if (locked) {
      const secs = Number(until) - Math.floor(Date.now() / 1000);
      $("lockState").innerHTML = '<span class="locked">LOCKED</span>';
      $("lockDetail").textContent =
        `cooling off until ${new Date(Number(until) * 1000).toLocaleString()} ` +
        `(${Math.floor(secs / 60)}m ${secs % 60}s left, ${locks} lock(s) so far)`;
      $("withdrawBtn").disabled = true;
    } else {
      $("lockState").innerHTML = '<span class="open">OPEN</span>';
      $("lockDetail").textContent = `${locks} lock(s) so far`;
      $("withdrawBtn").disabled = false;
    }
    if (account) {
      $("myBalance").textContent = fmtEth(await vault.balances(account));
    }
  } catch (e) {
    log("read error: " + (e.shortMessage || e.message));
  }
}

async function connect() {
  if (!window.ethereum) { log("No injected wallet found. Open this page in a wallet browser."); return; }
  const provider = new ethers.BrowserProvider(window.ethereum);
  const net = await provider.getNetwork();
  if (Number(net.chainId) !== C.baseSepoliaChainId) {
    await window.ethereum.request({
      method: "wallet_switchEthereumChain",
      params: [{ chainId: "0x" + C.baseSepoliaChainId.toString(16) }]
    });
  }
  signer = await provider.getSigner();
  account = await signer.getAddress();
  $("account").textContent = account;
  log("Connected " + account);
  refresh();
}

async function withSigner(contract, fn) {
  if (!signer) { await connect(); if (!signer) return; }
  try {
    const tx = await fn(contract.connect(signer));
    log("tx sent: " + tx.hash);
    await tx.wait();
    log("tx confirmed: " + tx.hash);
    refresh();
  } catch (e) {
    log("tx failed: " + (e.shortMessage || e.message));
  }
}

$("connectBtn").onclick = connect;
$("depositBtn").onclick = () =>
  withSigner(vault, (v) => v.deposit({ value: ethers.parseEther($("amount").value || "0") }));
$("withdrawBtn").onclick = () =>
  withSigner(vault, (v) => v.withdraw(ethers.parseEther($("amount").value || "0")));
$("crashBtn").onclick = () => withSigner(feed, (f) => f.crash(2000));
$("recoverBtn").onclick = async () => {
  const p = await feed.price();
  const np = (p * 125n) / 100n;
  withSigner(feed, (f) => f.setPrice(np));
};

renderContracts();
refresh();
setInterval(refresh, 5000);
