const videoInput = document.querySelector("#videoInput");
const processButton = document.querySelector("#processButton");
const inputPreview = document.querySelector("#inputPreview");
const outputPreview = document.querySelector("#outputPreview");
const downloadLink = document.querySelector("#downloadLink");
const statusBox = document.querySelector("#status");
const potholeCount = document.querySelector("#potholeCount");
const potholeRows = document.querySelector("#potholeRows");

let selectedFile = null;

function setStatus(message, busy = false) {
  statusBox.textContent = message;
  statusBox.classList.toggle("busy", busy);
}

function renderRows(potholes) {
  potholeRows.innerHTML = "";

  if (!potholes.length) {
    potholeRows.innerHTML = '<tr><td colspan="4">No potholes detected.</td></tr>';
    return;
  }

  for (const pothole of potholes) {
    const row = document.createElement("tr");
    row.innerHTML = `
      <td>${pothole.id}</td>
      <td>${pothole.frame}</td>
      <td>${Math.round(pothole.confidence * 100)}%</td>
      <td><span class="severity ${pothole.severity.toLowerCase()}">${pothole.severity}</span></td>
    `;
    potholeRows.appendChild(row);
  }
}

videoInput.addEventListener("change", () => {
  selectedFile = videoInput.files[0] || null;
  processButton.disabled = !selectedFile;
  outputPreview.removeAttribute("src");
  downloadLink.classList.add("disabled");
  downloadLink.href = "#";
  potholeCount.textContent = "0";
  renderRows([]);

  if (selectedFile) {
    inputPreview.src = URL.createObjectURL(selectedFile);
    setStatus("Video selected");
  } else {
    inputPreview.removeAttribute("src");
    setStatus("Ready");
  }
});

processButton.addEventListener("click", async () => {
  if (!selectedFile) return;

  const formData = new FormData();
  formData.append("video", selectedFile);

  processButton.disabled = true;
  setStatus("Running model...", true);

  try {
    const response = await fetch("/process", {
      method: "POST",
      body: formData,
    });

    const data = await response.json();
    if (!response.ok) {
      throw new Error(data.error || "Video processing failed.");
    }

    inputPreview.src = data.inputVideo;
    outputPreview.src = data.outputVideo;
    downloadLink.href = data.downloadUrl;
    downloadLink.classList.remove("disabled");
    potholeCount.textContent = data.potholeCount;
    renderRows(data.potholes);
    setStatus("Detection complete");
  } catch (error) {
    setStatus(error.message);
  } finally {
    processButton.disabled = false;
  }
});
